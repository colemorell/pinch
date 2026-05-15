//
//  PhoneSessionHandler.swift
//  pinch
//
//  Created by Cole Morell on 10/8/25.
//

import Foundation
import UIKit
import WatchConnectivity
import MediaPlayer

class PhoneSessionHandler: NSObject, WCSessionDelegate, ObservableObject {
    static let shared = PhoneSessionHandler()
    private var progressTimer: Timer?
    private var volumeView: MPVolumeView?
    private var lastArtworkData: String?

    private var player: MPMusicPlayerController?
    private var musicAccessGranted: Bool {
        get { UserDefaults.standard.bool(forKey: "musicAccessGranted") }
        set { UserDefaults.standard.set(newValue, forKey: "musicAccessGranted") }
    }

    override init() {
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
            
            // Initialize MPVolumeView for volume control UI (hidden)
            volumeView = MPVolumeView(frame: CGRect(x: -1000, y: -1000, width: 0, height: 0))
            if let window = UIApplication.shared.windows.first {
                window.addSubview(volumeView!)
            }
            
            // Setup a progress timer to send now playing updates periodically if access granted
            progressTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true, block: { [weak self] _ in
                guard let self = self else { return }
                if self.musicAccessGranted {
                    self.sendNowPlayingUpdate()
                }
            })
        }
    }

    deinit {
        progressTimer?.invalidate()
        if musicAccessGranted {
            NotificationCenter.default.removeObserver(self, name: .MPMusicPlayerControllerNowPlayingItemDidChange, object: player)
            NotificationCenter.default.removeObserver(self, name: .MPMusicPlayerControllerPlaybackStateDidChange, object: player)
            player?.endGeneratingPlaybackNotifications()
        }
        volumeView?.removeFromSuperview()
    }

    // MARK: - Music Monitoring Setup
    public func enableMusicMonitoring() {
        if player == nil {
            player = MPMusicPlayerController.systemMusicPlayer
        }
        musicAccessGranted = true
        print("Apple Music access granted, monitoring enabled.")
        
        NotificationCenter.default.removeObserver(self, name: .MPMusicPlayerControllerNowPlayingItemDidChange, object: player)
        NotificationCenter.default.removeObserver(self, name: .MPMusicPlayerControllerPlaybackStateDidChange, object: player)
        
        NotificationCenter.default.addObserver(self, selector: #selector(nowPlayingChanged), name: .MPMusicPlayerControllerNowPlayingItemDidChange, object: player)
        NotificationCenter.default.addObserver(self, selector: #selector(playbackStateChanged), name: .MPMusicPlayerControllerPlaybackStateDidChange, object: player)
        
        player?.beginGeneratingPlaybackNotifications()
        sendNowPlayingUpdate()
    }

    // MARK: - Handle messages from Watch
    func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        print("Received message from Watch: \(message)")
        if let command = message["command"] as? String {
            DispatchQueue.main.async {
                self.handleCommand(command)
            }
        } else if let request = message["request"] as? String, request == "status" {
            DispatchQueue.main.async {
                self.requestStatus()
            }
        }
        // Handle system volume control
        if let volume = message["setVolume"] as? Float ?? message["volume"] as? Float {
            DispatchQueue.main.async {
                print("Adjusting system volume to: \(volume)")
                self.setSystemVolume(volume / 100.0)
            }
        } else if let volume = message["setVolume"] as? Double ?? message["volume"] as? Double {
            DispatchQueue.main.async {
                print("Adjusting system volume to: \(volume)")
                self.setSystemVolume(Float(volume) / 100.0)
            }
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String : Any], replyHandler: @escaping ([String : Any]) -> Void) {
        print("Received message (with reply) from Watch: \(message)")
        if let command = message["command"] as? String {
            DispatchQueue.main.async {
                self.handleCommand(command)
                let litePayload = self.nowPlayingPayloadWithoutArtwork()
                replyHandler(litePayload)
            }
        } else if let request = message["request"] as? String, request == "status" {
            DispatchQueue.main.async {
                let litePayload = self.nowPlayingPayloadWithoutArtwork()
                replyHandler(litePayload)
            }
        } else if let volume = message["setVolume"] as? Float ?? message["volume"] as? Float {
            DispatchQueue.main.async {
                print("Adjusting system volume to: \(volume)")
                self.setSystemVolume(volume / 100.0)
                let litePayload = self.nowPlayingPayloadWithoutArtwork()
                replyHandler(litePayload)
            }
        } else if let volume = message["setVolume"] as? Double ?? message["volume"] as? Double {
            DispatchQueue.main.async {
                print("Adjusting system volume to: \(volume)")
                self.setSystemVolume(Float(volume) / 100.0)
                let litePayload = self.nowPlayingPayloadWithoutArtwork()
                replyHandler(litePayload)
            }
        } else {
            replyHandler(["error": "unknown_message"])
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String : Any]) {
        print("Received application context from Watch: \(applicationContext)")
        if let command = applicationContext["command"] as? String {
            DispatchQueue.main.async {
                self.handleCommand(command)
            }
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        print("WCSession reachability changed: \(session.isReachable)")
        if session.isReachable {
            if player == nil && musicAccessGranted {
                player = MPMusicPlayerController.systemMusicPlayer
                player?.beginGeneratingPlaybackNotifications()
            }
            DispatchQueue.main.async {
                self.sendNowPlayingUpdate()
            }
            session.sendMessage(["action": "getCurrentTrack"], replyHandler: nil, errorHandler: { error in
                print("getCurrentTrack request (reachability) failed: \(error.localizedDescription)")
            })
        } else {
            print("WCSession is not reachable — watch likely not active or disconnected.")
        }
    }

    private func handleCommand(_ command: String) {
        guard musicAccessGranted else {
            print("Received command: \(command). Music features disabled until user grants access.")
            sendNowPlayingUpdate()
            try? WCSession.default.updateApplicationContext(["acknowledgedCommand": command])
            return
        }

        if player == nil {
            player = MPMusicPlayerController.systemMusicPlayer
        }

        switch command {
        case "play":
            player?.play()
        case "pause":
            player?.pause()
        case "next":
            player?.skipToNextItem()
        case "previous":
            player?.skipToPreviousItem()
        default:
            break
        }

        print("Executed command: \(command)")
        sendNowPlayingUpdate()
        try? WCSession.default.updateApplicationContext(["acknowledgedCommand": command])
    }

    // MARK: - Volume Control
    // Re-enable system volume control via MPVolumeView
    private func setSystemVolume(_ volume: Float) {
        guard let volumeView = self.volumeView else { return }
        let clampedVolume = min(max(volume, 0.0), 1.0)
        for subview in volumeView.subviews {
            if let slider = subview as? UISlider {
                slider.setValue(clampedVolume, animated: false)
                // Send value changed event
                slider.sendActions(for: .valueChanged)
                break
            }
        }
    }

    // MARK: - Send Now Playing Updates
    private func nowPlayingPayload() -> [String: Any] {
        guard musicAccessGranted else {
            return ["title": "Unknown", "artist": "Unknown Artist", "isPlaying": false, "artworkData": ""]
        }

        if player == nil {
            player = MPMusicPlayerController.systemMusicPlayer
        }

        let nowPlayingItem = player?.nowPlayingItem
        let title = nowPlayingItem?.title ?? "Unknown"
        let artist = nowPlayingItem?.artist ?? "Unknown Artist"
        let isPlaying = player?.playbackState == .playing
        let currentTime = player?.currentPlaybackTime ?? 0.0
        let duration = nowPlayingItem?.playbackDuration ?? 0.0
        var artworkData = ""
        if let artwork = nowPlayingItem?.artwork,
           let image = artwork.image(at: CGSize(width: 60, height: 60)),
           let data = image.jpegData(compressionQuality: 0.3) {
            artworkData = data.base64EncodedString()
        }

        return [
            "title": title,
            "artist": artist,
            "isPlaying": isPlaying,
            "currentTime": currentTime,
            "duration": duration,
            "artworkData": artworkData
        ]
    }

    public func sendNowPlayingUpdate() {
        let payload = nowPlayingPayload()
        if let artworkData = payload["artworkData"] as? String, !artworkData.isEmpty {
            print("Sending artwork data length: \(artworkData.count)")
            if WCSession.default.isReachable {
                WCSession.default.transferUserInfo(payload)
            } else {
                try? WCSession.default.updateApplicationContext(payload)
            }
        } else {
            if WCSession.default.isReachable {
                WCSession.default.transferUserInfo(payload)
            } else {
                try? WCSession.default.updateApplicationContext(payload)
            }
        }
    }

    public func requestStatus() {
        sendNowPlayingUpdate()
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        print("WCSession activated: state=\(activationState.rawValue), error=\(String(describing: error))")
        // --- Patch: Actively push now playing info to Watch immediately upon activation ---
        DispatchQueue.main.async {
            self.sendNowPlayingUpdate()
        }
        // Also send a "getCurrentTrack" action to the Watch to trigger it to display info
        session.sendMessage(["action": "getCurrentTrack"], replyHandler: nil, errorHandler: { error in
            print("getCurrentTrack request (activation) failed: \(error.localizedDescription)")
        })
        session.sendMessage(["request": "status"], replyHandler: { [weak self] reply in
            self?.processIncomingMessage(reply)
        }, errorHandler: { error in
            print("Status request failed: \(error.localizedDescription)")
        })
        // Add retry delay to recheck connectivity
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if !WCSession.default.isReachable {
                print("Retrying connection to Watch...")
                WCSession.default.activate()
            }
        }
    }
    func sessionDidBecomeInactive(_ session: WCSession) {
        print("WCSession did become inactive")
    }
    func sessionDidDeactivate(_ session: WCSession) {
        print("WCSession did deactivate")
        WCSession.default.activate()
    }

    public func start() {
        if WCSession.isSupported() {
            if WCSession.default.delegate == nil {
                WCSession.default.delegate = self
                WCSession.default.activate()
            }
        }
        // Do not send now playing update until music access is granted
    }

    @objc private func nowPlayingChanged() {
        guard musicAccessGranted else { return }
        print("Now playing item changed.")
        sendNowPlayingUpdate()
    }

    @objc private func playbackStateChanged() {
        guard musicAccessGranted else { return }
        print("Playback state changed.")
        sendNowPlayingUpdate()
    }

    private var queuedCommand: String? = nil

    private func sendCommand(_ command: String) {
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(["command": command], replyHandler: nil, errorHandler: { error in
                print("WCSession send error: \(error.localizedDescription)")
            })
        } else {
            try? WCSession.default.updateApplicationContext(["command": command])
        }
    }

    private func processIncomingMessage(_ message: [String: Any]) {
        print("Received message: \(message)")
    }
    private func nowPlayingPayloadWithoutArtwork() -> [String: Any] {
        guard musicAccessGranted, let player = player else {
            return ["title": "Unknown", "artist": "Unknown Artist", "isPlaying": false]
        }
        let item = player.nowPlayingItem
        return [
            "title": item?.title ?? "Unknown",
            "artist": item?.artist ?? "Unknown Artist",
            "isPlaying": player.playbackState == .playing,
            "currentTime": player.currentPlaybackTime,
            "duration": item?.playbackDuration ?? 0.0
        ]
    }
}
