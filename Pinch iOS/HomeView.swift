//
//  HomeView.swift
//  pinch
//
//  Created by Cole Morell on 10/8/25.

import SwiftUI
import MediaPlayer
import UIKit
import AVFoundation
import WatchConnectivity

// MARK: - HomeView

struct HomeView: View {
    @AppStorage("musicAccessGranted") private var musicAccessGranted: Bool = false
    private var player: MPMusicPlayerController? {
        guard musicAccessGranted else { return nil }
        return MPMusicPlayerController.systemMusicPlayer
    }
    private let hiddenVolumeView = MPVolumeView(frame: .zero)

    // MARK: User Interface
    @State private var artworkImage: Image? = nil
    @State private var artistName: String = "Artist"
    @State private var trackName: String = "Song Title"
    @State private var glowColor: Color = .clear

    @State private var progress: CGFloat = 0.0

    @State private var canPlay: Bool = true
    @State private var canSkipNext: Bool = true
    @State private var canSkipPrev: Bool = true

    @State private var watchName: String = "Apple Watch"
    @State private var calibrationStatus: CalibrationStatus = .good
    @State private var calibrationTimer: Timer? = nil

    @State private var isAppleMusicActive: Bool = false

    @State private var volume: CGFloat = 0.5
    @State private var volumeObservation: NSKeyValueObservation?

    private let corner: CGFloat = 16
    private let pagePadding: CGFloat = 16

    private var currentVolume: CGFloat {
        CGFloat(AVAudioSession.sharedInstance().outputVolume)
    }

    private var isPlaying: Bool {
        player?.playbackState == .playing
    }

    private func setSystemVolume(_ value: Float) {
        if let slider = hiddenVolumeView.subviews.first(where: { $0 is UISlider }) as? UISlider {
            slider.value = value
        }
    }

    @State private var showWatchLearnMoreSheet = false
    @State private var showWatchAlert = false
    @State private var showTutorialVideoSheet = false
    @State private var showRecalibrationSheet = false
    @State private var showActionButtonSetupSheet = false
    @State private var showSettingsSheet = false
    @State private var showTutorialFlow = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {

                HStack(alignment: .center) {
                    Text("Home")
                        .font(.gotham(.bold, size: 34))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Image("pinch-pfp")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 32, height: 32)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .onTapGesture { showSettingsSheet = true }
                }
                .padding(.bottom, 12)

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Spacer()
                        ZStack {
                            Image("pinch-default")
                                .resizable()
                                .scaledToFill()
                                .frame(width: 220, height: 220)
                                .clipShape(RoundedRectangle(cornerRadius: corner))
                                .clipped()
                                .opacity(artworkImage == nil ? 1 : 0)
                            if let img = artworkImage {
                                img
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 220, height: 220)
                                    .clipShape(RoundedRectangle(cornerRadius: corner))
                                    .clipped()
                                    .shadow(color: glowColor.opacity(0.6), radius: 12, x: 0, y: 0)
                                    .opacity(artworkImage != nil ? 1 : 0)
                            }
                        }
                        .animation(.easeInOut(duration: 0.4), value: artworkImage)
                        Spacer()
                    }
                    .padding(.top, 8)

                    Text(trackName)
                        .font(.gotham(.bold, size: 18))
                        .foregroundColor(.black)

                    Text(artistName)
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                        .padding(.top, 2)
                        .padding(.bottom, 6)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Volume")
                            .font(.gotham(.book, size: 12))
                            .foregroundColor(Color(hex: "#F44B00"))
                        AdjustableBar(
                            value: $volume,
                            filled: Color(hex: "#F44B00"),
                            background: Color(hex: "#F44B00").opacity(0.25),
                            corner: corner
                        )
                        .frame(height: 18)
                        .onChange(of: volume) { newValue in
                            setSystemVolume(Float(newValue))
                        }
                        .onAppear {
                            volume = currentVolume
                            NotificationCenter.default.addObserver(forName: NSNotification.Name("AVSystemController_SystemVolumeDidChangeNotification"), object: nil, queue: .main) { notification in
                                if let volumeParam = notification.userInfo?["AVSystemController_AudioVolumeNotificationParameter"] as? Float {
                                    self.volume = CGFloat(volumeParam)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Duration")
                            .font(.gotham(.book, size: 12))
                            .foregroundColor(.black)
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: corner)
                                .fill(Color.black.opacity(0.25))
                            RoundedRectangle(cornerRadius: corner)
                                .fill(Color.black)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .mask(
                                    GeometryReader { geo in
                                        Rectangle()
                                            .frame(width: geo.size.width * progress)
                                    }
                                )
                        }
                        .frame(height: 18)
                    }

                    HStack(spacing: 28) {
                        ZStack {
                            Circle()
                                .fill(Color.black.opacity(backTapped ? 0.1 : 0))
                                .frame(width: 40, height: 40)
                            Image("back-1")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 26, height: 26)
                                .opacity(isAppleMusicActive ? 1.0 : 0.25)
                        }
                        .scaleEffect(backTapped ? 0.8 : 1.0)
                        .onTapGesture {
                            if isAppleMusicActive {
                                withAnimation(.easeInOut(duration: 0.1)) {
                                    backTapped = true
                                }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        backTapped = false
                                    }
                                }
                                skipPrevious()
                            }
                        }

                        ZStack {
                            Circle()
                                .fill(Color.black.opacity(playTapped ? 0.1 : 0))
                                .frame(width: 48, height: 48)
                            Image(isPlaying ? "pause-1" : "play-1")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 30, height: 30)
                                .opacity(isAppleMusicActive ? 1.0 : 0.25)
                        }
                        .scaleEffect(playTapped ? 0.8 : 1.0)
                        .onTapGesture {
                            if isAppleMusicActive {
                                withAnimation(.easeInOut(duration: 0.1)) {
                                    playTapped = true
                                }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        playTapped = false
                                    }
                                }
                                togglePlayPause()
                            }
                        }

                        ZStack {
                            Circle()
                                .fill(Color.black.opacity(skipTapped ? 0.1 : 0))
                                .frame(width: 40, height: 40)
                            Image("skip-1")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 26, height: 26)
                                .opacity(isAppleMusicActive ? 1.0 : 0.25)
                        }
                        .scaleEffect(skipTapped ? 0.8 : 1.0)
                        .onTapGesture {
                            if isAppleMusicActive {
                                withAnimation(.easeInOut(duration: 0.1)) {
                                    skipTapped = true
                                }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        skipTapped = false
                                    }
                                }
                                skipNext()
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
                    .padding(.bottom, 6)
                    .frame(maxWidth: .infinity, alignment: .center)
                }
                .padding(14)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: corner))

                VStack(alignment: .leading, spacing: 8) {
                    Text(watchName.isEmpty ? "Apple Watch" : watchName)
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 6)

                    HStack(spacing: 6) {
                        Text("Calibration Status -")
                            .font(.gotham(.medium, size: 18))
                            .foregroundColor(.black)

                        Text(calibrationStatus.label)
                            .font(.gotham(.medium, size: 18))
                            .foregroundColor(calibrationStatus.color)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 10)

                    Button(action: {
                        recalibrateTapped()
                        let generator = UIImpactFeedbackGenerator(style: .light)
                        generator.impactOccurred()
                    }) {
                        Text("Recalibrate")
                            .font(.gotham(.medium, size: 13))
                            .foregroundColor(.white)
                            .frame(height: 34)
                            .padding(.horizontal, 14)
                    }
                    .background(Color(hex: "#F44B00"))
                    .clipShape(Capsule())
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(14)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: corner))

                // Action Button Setup Card
                VStack(alignment: .leading, spacing: 0) {
                    Image("action-pinch")
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .aspectRatio(1120.0/600.0, contentMode: .fit)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.clear, lineWidth: 0)
                        )
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Set Up Action Button")
                            .font(.gotham(.medium, size: 18))
                            .foregroundColor(.black)
                        Text("Add the ‘Open Pinch’ shortcut to your iPhone and link it to your Apple Watch Action Button for quick access.")
                            .font(.gotham(.book, size: 14))
                            .foregroundColor(.black)
                            .padding(.top, 10)
                            .padding(.bottom, 10)
                        Button(action: {
                            showActionButtonSetupSheet = true
                        }) {
                            Text("Learn How")
                                .font(.gotham(.medium, size: 13))
                                .foregroundColor(.white)
                                .frame(height: 34)
                                .padding(.horizontal, 14)
                        }
                        .background(Color(hex: "#F44B00"))
                        .clipShape(Capsule())
                    }
                    .padding(16)
                }
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .shadow(color: Color.black.opacity(0.09), radius: 8, x: 0, y: 3)

                VStack(alignment: .leading, spacing: 0) {
                    Image("tutorial-pinch")
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .aspectRatio(1120.0/600.0, contentMode: .fit)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.clear, lineWidth: 0)
                        )
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Watch the Pinch Tutorial")
                            .font(.gotham(.medium, size: 18))
                            .foregroundColor(.black)
                        Text("Watch this short video walkthrough to learn how to use Pinch and get the most accurate calibration results.")
                            .font(.gotham(.book, size: 14))
                            .foregroundColor(.black)
                            .padding(.top, 10)
                            .padding(.bottom, 10)
                        Button(action: {
                            showTutorialVideoSheet = true
                        }) {
                            Text("Watch")
                                .font(.gotham(.medium, size: 13))
                                .foregroundColor(.white)
                                .frame(height: 34)
                                .padding(.horizontal, 14)
                        }
                        .background(Color(hex: "#F44B00"))
                        .clipShape(Capsule())
                    }
                    .padding(16)
                }
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .shadow(color: Color.black.opacity(0.09), radius: 8, x: 0, y: 3)

                VStack(alignment: .leading, spacing: 0) {
                    Image("watch-app")
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .aspectRatio(1120.0/600.0, contentMode: .fit)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.clear, lineWidth: 0)
                        )
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Watch App Required")
                            .font(.gotham(.medium, size: 18))
                            .foregroundColor(.black)
                        Text("To use Pinch on your wrist, make sure the Pinch Watch app is installed on your Apple Watch and paired with your iPhone.")
                            .font(.gotham(.book, size: 14))
                            .foregroundColor(.black)
                            .padding(.top, 10)
                            .padding(.bottom, 10)
                        HStack(spacing: 12) {
                            Button(action: {
                                if let url = URL(string: "itms-watchs://") {
                                    UIApplication.shared.open(url)
                                }
                            }) {
                                Text("Open Watch App")
                                    .font(.gotham(.medium, size: 13))
                                    .foregroundColor(.white)
                                    .frame(height: 34)
                                    .padding(.horizontal, 14)
                            }
                            .background(Color(hex: "#F44B00"))
                            .clipShape(Capsule())

                            Button(action: {
                                showWatchLearnMoreSheet = true
                            }) {
                                Text("Learn More")
                                    .font(.gotham(.medium, size: 13))
                                    .foregroundColor(Color(hex: "#F44B00"))
                                    .frame(height: 34)
                                    .padding(.horizontal, 14)
                            }
                            .background(Color.clear)
                            .overlay(
                                Capsule()
                                    .stroke(Color(hex: "#F44B00"), lineWidth: 2)
                            )
                            .clipShape(Capsule())
                        }
                    }
                    .padding(16)
                }
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .shadow(color: Color.black.opacity(0.09), radius: 8, x: 0, y: 3)

                // Pinch Tutorial Flow Card
                VStack(alignment: .leading, spacing: 0) {
                    Image("pinch-tutorial")
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .aspectRatio(1120.0/600.0, contentMode: .fit)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.clear, lineWidth: 0)
                        )
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Learn How to Use Pinch")
                            .font(.gotham(.medium, size: 18))
                            .foregroundColor(.black)
                        Text("Follow our step-by-step tutorial to master Pinch gestures and get the most out of your Apple Watch experience. We'll guide you through setup, calibration, and using Pinch in everyday scenarios.")
                            .font(.gotham(.book, size: 14))
                            .foregroundColor(.black)
                            .padding(.top, 10)
                            .padding(.bottom, 10)
                        Button(action: {
                            withAnimation {
                                showTutorialFlow = true
                            }
                        }) {
                            Text("Start Tutorial")
                                .font(.gotham(.medium, size: 13))
                                .foregroundColor(.white)
                                .frame(height: 34)
                                .padding(.horizontal, 14)
                        }
                        .background(Color(hex: "#F44B00"))
                        .clipShape(Capsule())
                    }
                    .padding(16)
                }
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .shadow(color: Color.black.opacity(0.09), radius: 8, x: 0, y: 3)
            }
            .padding(.horizontal, pagePadding)
            .padding(.top, 16)
        }
        .background(Color(hex: "#F5F5F5").ignoresSafeArea())
        .onAppear {
            if musicAccessGranted {
                PhoneSessionHandler.shared.enableMusicMonitoring()
            }
            if musicAccessGranted {
                updateNowPlaying()
                NotificationCenter.default.addObserver(forName: .MPMusicPlayerControllerNowPlayingItemDidChange, object: nil, queue: .main) { _ in
                    updateNowPlaying()
                }
                NotificationCenter.default.addObserver(forName: .MPMusicPlayerControllerPlaybackStateDidChange, object: nil, queue: .main) { _ in
                    updateNowPlaying()
                }
            }
            volume = currentVolume
            volumeObservation = AVAudioSession.sharedInstance().observe(\.outputVolume, options: [.new]) { session, change in
                if let newValue = change.newValue {
                    DispatchQueue.main.async {
                        self.volume = CGFloat(newValue)
                    }
                }
            }

            calibrationTimer?.invalidate()
            calibrationTimer = Timer.scheduledTimer(withTimeInterval: 60 * 60 * 24 * 30, repeats: true) { _ in
                switch calibrationStatus {
                case .good:
                    calibrationStatus = .unreliable
                case .unreliable:
                    calibrationStatus = .poor
                case .poor:
                    calibrationTimer?.invalidate()
                }
            }
        }
        .onDisappear {
            volumeObservation?.invalidate()
            volumeObservation = nil
            NotificationCenter.default.removeObserver(self, name: NSNotification.Name("AVSystemController_SystemVolumeDidChangeNotification"), object: nil)
            calibrationTimer?.invalidate()
            calibrationTimer = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("ShowWatchTutorialSheet"))) { _ in
            showTutorialVideoSheet = true
        }
        .onReceive(Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()) { _ in
            guard musicAccessGranted, let player = player else { return }
            if let nowPlaying = player.nowPlayingItem, player.playbackState == .playing {
                let duration = nowPlaying.playbackDuration
                if duration > 0 {
                    progress = CGFloat(player.currentPlaybackTime / duration)
                }
            }
        }
        .navigationBarHidden(true)
        .sheet(isPresented: $showWatchLearnMoreSheet) {
            WatchLearnMoreSheet()
        }
        .sheet(isPresented: $showTutorialVideoSheet) {
            TutorialVideoSheet()
        }
        .sheet(isPresented: $showActionButtonSetupSheet) {
            ActionButtonSetupSheet()
        }
        .sheet(isPresented: $showSettingsSheet) {
            SettingsView()
        }
        .fullScreenCover(isPresented: $showTutorialFlow) {
            TutorialViewLite()
                .transition(.move(edge: .trailing))
        }
        .alert("Follow the steps on your Apple Watch", isPresented: $showRecalibrationSheet) {
            Button("OK", role: .cancel) {
                showRecalibrationSheet = false
            }
        } message: {
            Text("You need to recalibrate your Apple Watch to use the volume control.")
        }
        .alert("Open on Apple Watch", isPresented: $showWatchAlert) {
            Button("Open Watch App") {
                if let url = URL(string: "itms-watchs://") {
                    UIApplication.shared.open(url)
                }
            }
            Button("Dismiss", role: .cancel) {
                showWatchAlert = false
            }
        } message: {
            Text("Use your Apple Watch to complete recalibration.")
        }
    }

    @State private var backTapped = false
    @State private var skipTapped = false
    @State private var playTapped = false

    // MARK: - Actions (wire to your session handler later)
    private func togglePlayPause() {
        guard musicAccessGranted, isAppleMusicActive, let player = player else { return }
        if isPlaying {
            player.pause()
        } else {
            player.play()
        }
        haptic(style: .soft)
    }

    private func skipNext() {
        guard musicAccessGranted, isAppleMusicActive, let player = player else { return }
        player.skipToNextItem()
        haptic(style: .light)
    }

    private func skipPrevious() {
        guard musicAccessGranted, isAppleMusicActive, let player = player else { return }
        player.skipToPreviousItem()
        haptic(style: .light)
    }

    private func recalibrateTapped() {
        haptic(style: .medium)
        // Try to send a message to the paired Apple Watch app using WCSession
        if WCSession.isSupported() {
            let session = WCSession.default
            if session.isPaired && session.isWatchAppInstalled {
                session.activate()
                if session.isReachable {
                    session.sendMessage(["action": "startRecalibration"], replyHandler: { reply in
                        print("[iOS] Watch acknowledged startRecalibration: \(reply)")
                    }, errorHandler: { error in
                        print("[iOS] Failed to send startRecalibration: \(error.localizedDescription)")
                    })
                    print("[iOS] Sent startRecalibration message to Watch.")
                } else {
                    print("[iOS] Watch not reachable for calibration.")
                }
                showRecalibrationSheet = true
                return
            }
        }
        // fallback: show the old alert if no watch
        showWatchAlert = true
    }

    private func haptic(style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let gen = UIImpactFeedbackGenerator(style: style)
        gen.impactOccurred()
    }
    // (watchRecalibrationAlert removed; alert and confirmationDialog are now attached directly to the main view)

    private func updateNowPlaying() {
        guard musicAccessGranted, let player = player else {
            isAppleMusicActive = false
            artistName = "Artist"
            trackName = "Song Title"
            artworkImage = Image("pinch-default")
            glowColor = .clear
            progress = 0.0
            return
        }
        if let nowPlaying = player.nowPlayingItem {
            print("Now playing item found")
            isAppleMusicActive = true
            artistName = nowPlaying.artist ?? "Artist"
            trackName = nowPlaying.title ?? "Song Title"
            if let artwork = nowPlaying.artwork {
                let uiImage = artwork.image(at: CGSize(width: 220, height: 220))
                if let uiImage = uiImage {
                    artworkImage = Image(uiImage: uiImage)
                    if let avgColor = uiImage.averageColor() {
                        glowColor = Color(avgColor)
                    } else {
                        glowColor = .clear
                    }
                } else {
                    artworkImage = Image("pinch-default")
                    glowColor = .clear
                }
            } else {
                artworkImage = Image("pinch-default")
                glowColor = .clear
            }
            if let currentPlaybackTime = player.currentPlaybackTime as Double?,
               let playbackDuration = nowPlaying.playbackDuration as Double?,
               playbackDuration > 0 {
                progress = CGFloat(currentPlaybackTime / playbackDuration)
            } else {
                progress = 0.0
            }
        } else {
            print("No now playing item")
            isAppleMusicActive = false
            artistName = "Artist"
            trackName = "Song Title"
            artworkImage = Image("pinch-default")
            glowColor = .clear
            progress = 0.0
        }
    }
}

// MARK: - Calibration Status

enum CalibrationStatus {
    case good, unreliable, poor

    var label: String {
        switch self {
        case .good: return "Good"
        case .unreliable: return "Unreliable"
        case .poor: return "Poor"
        }
    }
    var color: Color {
        switch self {
        case .good: return Color(hex: "#29BF4E")
        case .unreliable: return Color(hex: "#E3D325")
        case .poor: return Color(hex: "#E32525")
        }
    }
}

// MARK: - AdjustableBar (custom draggable bar with haptics)

struct AdjustableBar: View {
    @Binding var value: CGFloat
    var filled: Color
    var background: Color
    var corner: CGFloat
    var hapticOnStep: Bool = false

    @GestureState private var dragLocation: CGFloat = .zero
    @State private var lastStep: Int = -1

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let filledWidth = max(0, min(width * value, width))

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: corner)
                    .fill(background)

                RoundedRectangle(cornerRadius: corner)
                    .fill(filled)
                    .frame(width: filledWidth)
            }
            .contentShape(RoundedRectangle(cornerRadius: corner))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($dragLocation) { newVal, state, _ in
                        state = newVal.location.x
                    }
                    .onChanged { g in
                        let x = max(0, min(g.location.x, width))
                        let newVal = x / width
                        let stepped = Int((newVal * 100).rounded(.toNearestOrEven))

                        value = newVal

                        if hapticOnStep && stepped != lastStep && stepped % 5 == 0 {
                            let gen = UIImpactFeedbackGenerator(style: .light)
                            gen.impactOccurred()
                            lastStep = stepped
                        }
                    }
                    .onEnded { _ in
                        lastStep = -1
                    }
            )
        }
    }
}

// MARK: - Styles & Helpers

struct CTAButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 18)
            .background(
                Capsule()
                    .fill(Color(hex: "#F44B00"))
                    .opacity(configuration.isPressed ? 0.85 : 1.0)
            )
    }
}

struct CompactCTAButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                Capsule()
                    .fill(Color(hex: "#F44B00"))
                    .opacity(configuration.isPressed ? 0.85 : 1.0)
            )
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0; Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: (a,r,g,b) = (255,(int>>8)*17, (int>>4 & 0xF)*17, (int & 0xF)*17)
        case 6: (a,r,g,b) = (255,int>>16, int>>8 & 0xFF, int & 0xFF)
        case 8: (a,r,g,b) = (int>>24, int>>16 & 0xFF, int>>8 & 0xFF, int & 0xFF)
        default:(a,r,g,b) = (255,0,0,0)
        }
        self.init(.sRGB,
                  red: Double(r)/255,
                  green: Double(g)/255,
                  blue: Double(b)/255,
                  opacity: Double(a)/255)
    }
}

enum GothamWeight {
    case book, medium, bold

    var systemWeight: Font.Weight {
        switch self {
        case .book: return .regular
        case .medium: return .medium
        case .bold: return .bold
        }
    }
}

extension Font {
    static func gotham(_ weight: GothamWeight, size: CGFloat) -> Font {
        .system(size: size, weight: weight.systemWeight)
    }
}


// MARK: - UIImage Average Color Extension

extension UIImage {
    func averageColor() -> UIColor? {
        guard let inputImage = CIImage(image: self) else { return nil }
        let extent = inputImage.extent
        let context = CIContext(options: [.workingColorSpace: kCFNull!])
        let filter = CIFilter(name: "CIAreaAverage", parameters: [
            kCIInputImageKey: inputImage,
            kCIInputExtentKey: CIVector(cgRect: extent)
        ])
        guard let outputImage = filter?.outputImage else { return nil }

        var bitmap = [UInt8](repeating: 0, count: 4)
        context.render(outputImage,
                       toBitmap: &bitmap,
                       rowBytes: 4,
                       bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                       format: .RGBA8,
                       colorSpace: nil)

        return UIColor(red: CGFloat(bitmap[0]) / 255.0,
                       green: CGFloat(bitmap[1]) / 255.0,
                       blue: CGFloat(bitmap[2]) / 255.0,
                       alpha: 1.0)
    }
}

// MARK: - Watch Learn More Sheet

struct WatchLearnMoreSheet: View {
    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Spacer().frame(height: 8)
                    Image("watch-app")
                        .resizable()
                        .scaledToFill()
                        .aspectRatio(1120.0/600.0, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .clipped()
                    Text("Installing the Watch App")
                        .font(.gotham(.bold, size: 22))
                        .foregroundColor(.black)
                    Text("To use Pinch on your wrist, you need to install the Pinch Watch app on your Apple Watch and ensure your watch is paired with your iPhone.")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)

                    Text("How to install:")
                        .font(.gotham(.medium, size: 15))
                        .foregroundColor(.black)
                    Spacer().frame(height: 4)
                    Text("""
1. Open the Watch app on your iPhone.
2. Scroll down to “Available Apps” and find “Pinch.”
3. Tap “Install” next to Pinch.
4. Wait for the app to appear under “Installed on Apple Watch.”
""")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)

                    Text("Troubleshooting:")
                        .font(.gotham(.medium, size: 15))
                        .foregroundColor(.black)
                    Spacer().frame(height: 4)
                    Text("""
- If you don’t see Pinch in the list, make sure your Apple Watch is properly paired with your iPhone and that your iPhone has the latest version of the Pinch app installed from the App Store.
- If installation fails, restart both your iPhone and Apple Watch, then try again.
- If the app seems stuck on “Installing,” check your Wi-Fi and Bluetooth connections, and ensure your devices are close together.
- If Pinch still doesn’t appear, open the App Store on your watch and try searching for “Pinch” to install directly.
""")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)

                    Text("Permissions:")
                        .font(.gotham(.medium, size: 15))
                        .foregroundColor(.black)
                    Spacer().frame(height: 4)
                    Text("""
After installing, open the Pinch app on your watch. Grant any permissions requested (such as Motion & Fitness, Bluetooth, or Notifications) for full functionality. You can adjust permissions later in the Watch app or Settings app on your iPhone.
""")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)

                    Text("Pairing Issues:")
                        .font(.gotham(.medium, size: 15))
                        .foregroundColor(.black)
                    Spacer().frame(height: 4)
                    Text("""
If the app does not appear or function as expected, check that your Apple Watch is unlocked and connected, and that Bluetooth is enabled on your iPhone. Try toggling Airplane Mode on and off on both devices.
""")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)

                    Text("Reinstallation:")
                        .font(.gotham(.medium, size: 15))
                        .foregroundColor(.black)
                    Spacer().frame(height: 4)
                    Text("""
To reinstall, delete Pinch from your watch (in the Watch app or on the watch itself), restart your iPhone and Apple Watch, and follow the installation steps again.
""")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)

                    Spacer().frame(height: 8)
                }
                .padding(24)
            }
            LinearGradient(
                gradient: Gradient(stops: [
                    .init(color: .white.opacity(0.9), location: 0.0),
                    .init(color: .white.opacity(0.0), location: 1.0)
                ]),
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 80)
            .allowsHitTesting(false)
            .zIndex(1)
        }
        .background(Color(hex: "#F5F5F5").ignoresSafeArea())
        .presentationDetents([.fraction(0.85)])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - VimeoPlayerView (UIViewRepresentable)

import WebKit

struct VimeoPlayerView: UIViewRepresentable {
    let urlString: String

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.scrollView.isScrollEnabled = false
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.allowsBackForwardNavigationGestures = false
        webView.configuration.allowsInlineMediaPlayback = true
        webView.configuration.mediaTypesRequiringUserActionForPlayback = []
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        let embedHTML = """
        <!DOCTYPE html>
        <html lang="en">
        <head>
          <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0">
          <style>
            html, body {
              margin: 0;
              padding: 0;
              background: transparent;
              height: 100%;
              width: 100%;
            }
          </style>
        </head>
        <body>
          <div style="padding:56.25% 0 0 0;position:relative;">
            <iframe src="https://player.vimeo.com/video/1126554011?badge=0&amp;autopause=0&amp;player_id=0&amp;app_id=58479"
              frameborder="0"
              allow="autoplay; fullscreen; picture-in-picture; clipboard-write; encrypted-media; web-share"
              referrerpolicy="strict-origin-when-cross-origin"
              style="position:absolute;top:0;left:0;width:100%;height:100%;"
              title="Pinch">
            </iframe>
          </div>
          <script src="https://player.vimeo.com/api/player.js"></script>
        </body>
        </html>
        """
        uiView.loadHTMLString(embedHTML, baseURL: nil)
    }
}

// MARK: - Tutorial Video Sheet

struct TutorialVideoSheet: View {
    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Spacer().frame(height: 16)
                    VimeoPlayerView(urlString: "https://vimeo.com/1072014732")
                        .frame(maxWidth: .infinity)
                        .aspectRatio(16/9, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Text("Using Pinch Effectively")
                        .font(.gotham(.bold, size: 22))
                        .foregroundColor(.black)
                    Text("To get the most accurate and natural experience with Pinch, follow these steps:")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                    Text("1. Wear your Apple Watch securely above your wrist bone, with the display facing up and the band snug but comfortable. This helps the sensors capture your movements accurately.")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                    Text("2. Open the Pinch app on your iPhone and make sure your Apple Watch is connected. Then open the Pinch app on your watch. The apps will connect automatically.")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                    Text("3. To calibrate, tap 'Recalibrate' on your iPhone. You’ll feel a gentle haptic tap on your wrist and may hear a soft sound from your watch to signal calibration has started.")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                    Text("4. When prompted, rest your arm naturally by your side or on a table. Relax your wrist and hand. Wait for the next haptic or sound cue.")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                    Text("5. After the cue, pinch your thumb and index finger together firmly and hold for a second. You’ll feel another haptic tap and hear a sound when the gesture is detected. Repeat if asked, following the on-screen instructions.")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                    Text("6. Once calibration is complete, try pinching naturally as you would in daily use. The app should respond instantly, with a gentle haptic and a quick sound for feedback.")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                    Text("Tips: For best results, keep your arm relaxed and avoid twisting your wrist or tensing your muscles. If Pinch feels less responsive, recalibrate or adjust your watch position. Recalibrate every few weeks or after moving your watch.")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                    Text("Troubleshooting: If gestures aren’t detected, check that Bluetooth is on, both apps are open, and your watch is unlocked and nearby. Restart your devices if connection issues continue.")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                    Spacer().frame(height: 8)
                }
                .padding(24)
            }
            LinearGradient(
                gradient: Gradient(stops: [
                    .init(color: .white.opacity(0.9), location: 0.0),
                    .init(color: .white.opacity(0.0), location: 1.0)
                ]),
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 80)
            .allowsHitTesting(false)
            .zIndex(1)
        }
        .background(Color(hex: "#F5F5F5").ignoresSafeArea())
        .presentationDetents([.fraction(0.85)])
        .presentationDragIndicator(.visible)
    }
}


// MARK: - Action Button Setup Sheet

struct ActionButtonSetupSheet: View {
    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Spacer().frame(height: 8)
                    Image("action-pinch")
                        .resizable()
                        .scaledToFill()
                        .aspectRatio(1120.0/600.0, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .clipped()
                    Text("Set Up the Action Button")
                        .font(.gotham(.bold, size: 22))
                        .foregroundColor(.black)
                    Text("Quickly access Pinch using your Apple Watch’s Action Button. Follow these steps:")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                    Spacer().frame(height: 6)
                    Group {
                        Text("1. Tap below to add the shortcut.")
                            .font(.gotham(.medium, size: 15))
                            .foregroundColor(.black)
                        Link(destination: URL(string: "https://www.icloud.com/shortcuts/120677ee121449a6947dffbd321c9a87")!) {
                            Text("Add “Open Pinch” Shortcut")
                                .font(.gotham(.medium, size: 15))
                                .foregroundColor(Color(hex: "#F44B00"))
                                .underline()
                        }
                        Spacer().frame(height: 8)
                        Text("2. On your Apple Watch, go to Settings > Action Button > Action > Shortcut.")
                            .font(.gotham(.medium, size: 15))
                            .foregroundColor(.black)
                        Text("3. Choose “Open Pinch App” from the list.")
                            .font(.gotham(.medium, size: 15))
                            .foregroundColor(.black)
                    }
                    Spacer().frame(height: 18)
                    Text("Now, whenever you press your Apple Watch’s Action Button, Pinch will open instantly on your iPhone for quick control.")
                        .font(.gotham(.book, size: 13))
                        .foregroundColor(.black)
                }
                .padding(24)
            }
            LinearGradient(
                gradient: Gradient(stops: [
                    .init(color: .white.opacity(0.9), location: 0.0),
                    .init(color: .white.opacity(0.0), location: 1.0)
                ]),
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 80)
            .allowsHitTesting(false)
            .zIndex(1)
        }
        .background(Color(hex: "#F5F5F5").ignoresSafeArea())
        .presentationDetents([.fraction(0.85)])
        .presentationDragIndicator(.visible)
    }
}


// MARK: - Settings View

struct SettingsView: View {
    @AppStorage("shakeSensitivity") private var shakeSensitivity: Int = 1
    @AppStorage("shakeType") private var shakeType: Int = 0

    @State private var localShakeType: Int = 0

    @State private var syncWithAppleMusic: Bool = true

    // Track the last known haptic step for shake sensitivity slider
    @State private var lastHapticStep: Int? = nil

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color(hex: "#F5F5F5").ignoresSafeArea()
            VStack(spacing: 18) {
                Spacer().frame(height: 12)
                // Shake Sensitivity Container
                VStack(alignment: .leading, spacing: 14) {
                    Text("Shake Sensitivity")
                        .font(.gotham(.medium, size: 16))
                        .foregroundColor(.black)
                        .padding(.bottom, 0)
                    // Divider line
                    Rectangle()
                        .fill(Color.black.opacity(0.08))
                        .frame(height: 1)
                        .padding(.horizontal, 2)
                        .padding(.bottom, 6)
                    HStack {
                        Text("Low")
                            .font(.gotham(.book, size: 12))
                            .foregroundColor(.gray)
                        Slider(value: Binding(
                            get: { Double(shakeSensitivity) },
                            set: { newValue in
                                let rounded = Int(newValue.rounded())
                                shakeSensitivity = rounded
                                print("[Settings] Shake sensitivity updated to \(rounded)")
                                // --- WCSession sync for shake sensitivity ---
                                if WCSession.default.isReachable {
                                    WCSession.default.sendMessage(["shakeSensitivity": rounded], replyHandler: nil, errorHandler: { error in
                                        print("[Settings] Failed to send shake sensitivity: \(error.localizedDescription)")
                                    })
                                } else {
                                    print("[Settings] Watch not reachable for shake sensitivity update.")
                                }
                                // --- End WCSession sync ---
                                if lastHapticStep != rounded {
                                    let generator = UIImpactFeedbackGenerator(style: .light)
                                    generator.impactOccurred()
                                    lastHapticStep = rounded
                                }
                            }
                        ), in: 0...2, step: 1)
                            .accentColor(Color(hex: "#F44B00"))
                        Text("High")
                            .font(.gotham(.book, size: 12))
                            .foregroundColor(.gray)
                    }
                }
                .padding(20)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.horizontal, 20)

                // Shake Type Container
                VStack(alignment: .leading, spacing: 0) {
                    Text("Shake Type")
                        .font(.gotham(.medium, size: 16))
                        .foregroundColor(.black)
                        .padding(.bottom, 0)
                        .padding(.top, 2)
                        .padding(.leading, 0)
                    VStack(spacing: 0) {
                        // Double Shake Row
                        HStack {
                            Text("Double Shake")
                                .font(.gotham(.book, size: 14))
                                .foregroundColor(.black)
                            Spacer()
                            CustomToggle(isOn: Binding(
                                get: { shakeType == 0 },
                                set: { val in
                                    if val {
                                        shakeType = 0
                                        // --- WCSession sync for shakeType ---
                                        if WCSession.default.isReachable {
                                            WCSession.default.sendMessage(["shakeType": shakeType], replyHandler: nil, errorHandler: { error in
                                                print("[Settings] Failed to send shake type: \(error.localizedDescription)")
                                            })
                                        } else {
                                            print("[Settings] Watch not reachable for shake type update.")
                                        }
                                        // --- End WCSession sync ---
                                    }
                                }
                            ))
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 2)
                        // Divider line
                        Rectangle()
                            .fill(Color.black.opacity(0.08))
                            .frame(height: 1)
                            .padding(.horizontal, 2)
                        // Triple Shake Row
                        HStack {
                            Text("Triple Shake")
                                .font(.gotham(.book, size: 14))
                                .foregroundColor(.black)
                            Spacer()
                            CustomToggle(isOn: Binding(
                                get: { shakeType == 1 },
                                set: { val in
                                    if val {
                                        shakeType = 1
                                        // --- WCSession sync for shakeType ---
                                        if WCSession.default.isReachable {
                                            WCSession.default.sendMessage(["shakeType": shakeType], replyHandler: nil, errorHandler: { error in
                                                print("[Settings] Failed to send shake type: \(error.localizedDescription)")
                                            })
                                        } else {
                                            print("[Settings] Watch not reachable for shake type update.")
                                        }
                                        // --- End WCSession sync ---
                                    }
                                }
                            ))
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 2)
                    }
                }
                .padding(20)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.horizontal, 20)

                // Sync with Apple Music Container
                VStack(alignment: .leading, spacing: 0) {
                    Text("Apple Music Integration")
                        .font(.gotham(.medium, size: 16))
                        .foregroundColor(.black)
                        .padding(.bottom, 0)
                        .padding(.top, 2)
                        .padding(.leading, 0)
                    HStack {
                        Text("Sync with Apple Music")
                            .font(.gotham(.book, size: 14))
                            .foregroundColor(.black)
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { syncWithAppleMusic },
                            set: { val in
                                if val {
                                    let status = MPMediaLibrary.authorizationStatus()
                                    switch status {
                                    case .notDetermined:
                                        MPMediaLibrary.requestAuthorization { result in
                                            // You may handle the result if needed
                                        }
                                    case .denied, .restricted:
                                        if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                                            UIApplication.shared.open(settingsURL)
                                        }
                                    default:
                                        syncWithAppleMusic = true
                                    }
                                } else {
                                    // Toggled off: just update the state variable
                                    syncWithAppleMusic = false
                                }
                            }
                        ))
                        .toggleStyle(SwitchToggleStyle(tint: Color(hex: "#F44B00")))
                        .labelsHidden()
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 2)
                }
                .padding(20)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.horizontal, 20)

                Spacer()
            }
            // Footer text
            Text("Version 1.0")
                .font(.gotham(.book, size: 11))
                .foregroundColor(.gray)
                .padding(.leading, 28)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .presentationDetents([.fraction(0.85)])
        .presentationDragIndicator(.visible)
        .onAppear {
            print("[Settings] Current stored sensitivity: \(shakeSensitivity)")
        }
    }

}

// MARK: - Custom Toggle
private struct CustomToggle: View {
    @Binding var isOn: Bool
    var body: some View {
        Toggle("", isOn: $isOn)
            .toggleStyle(SwitchToggleStyle(tint: Color(hex: "#F44B00")))
            .labelsHidden()
    }
}
