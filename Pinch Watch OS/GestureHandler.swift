//
//  GestureHandler.swift
//  pinch
//
//  Created by Cole Morell on 10/8/25.
//


import Foundation
import CoreMotion
import WatchKit
import WatchConnectivity

class GestureHandler: NSObject, ObservableObject, WCSessionDelegate {
    // Keep the watch screen awake during volume control
    private var runtimeSession: WKExtendedRuntimeSession?
    var isCalibrated: Bool {
        let hasWristDown = UserDefaults.standard.object(forKey: "wristDownGravityZ") != nil
        let hasViewing = UserDefaults.standard.object(forKey: "viewingGravityZ") != nil
        return hasWristDown && hasViewing
    }
    // MARK: - Shake Settings
    private var shakeSensitivity: Int {
        UserDefaults.standard.integer(forKey: "shakeSensitivity")
    }
    private var shakeType: Int {
        UserDefaults.standard.integer(forKey: "shakeType")
    }
    // Shake counter for multi-shake detection
    private var shakeCount: Int = 0
    private var isAppActive: Bool {
        WKExtension.shared().applicationState == .active
    }
    var motionManager = CMMotionManager()
    private var session: WCSession?
    @Published var isPlaying: Bool = false
    @Published var pointA: Double? = nil
    @Published var pointB: Double? = nil
    private var currentPitch: Double? = nil
    private var wristDownPitch: Double? = nil
    private var viewingPitch: Double? = nil
    @Published var wristDownGravityZ: Double? = nil
    @Published var viewingGravityZ: Double? = nil
    @Published var artistName: String = ""
    @Published var trackName: String = ""
    @Published var artworkData: Data? = nil
    @Published var progress: Double = 0
    @Published var duration: Double = 0
    @Published var latestGyroY: Double? = nil
    @Published var calibrationStep: Int = 0 // 0 = not started, 1 = A pending, 2 = B pending, 3 = done
    @Published var isVolumeControlActive: Bool = false
    @Published var showVolumeView: Bool = false
    // Stores the baseline pitch at the start of a volume control session
    private var sessionBaselinePitch: Double? = nil

    private var lastPinchTime: Date? = nil
    private let doublePinchInterval: TimeInterval = 0.5

    private var queuedCommand: String? = nil

    private var lastRotationTimestamp: Date? = nil
    private var volumeControlTimer: Timer? = nil
    @Published var lastSentVolume: Int = -1

    private var lastVolumeYaw: Double? = nil
    @Published var volumeAdjustmentInProgress: Bool = false
    private var lastShakeTime: Date? = nil
    private var lastShakeDetectedTime: Date? = nil
    private var initialPhoneVolume: Int = 50
    private var neutralYaw: Double? = nil
    
    override init() {
        super.init()
        // Load calibration data from UserDefaults
        let defaults = UserDefaults.standard
        if let savedA = defaults.value(forKey: "pointA") as? Double {
            self.pointA = savedA
        }
        if let savedB = defaults.value(forKey: "pointB") as? Double {
            self.pointB = savedB
        }
        self.wristDownGravityZ = defaults.double(forKey: "wristDownGravityZ")
        self.viewingGravityZ = defaults.double(forKey: "viewingGravityZ")
        if self.pointA != nil && self.pointB != nil {
            self.calibrationStep = 3
        }
        if WCSession.isSupported() {
            session = WCSession.default
            session?.delegate = self
            session?.activate()
        }
        startMotionUpdates()
    }
    
    // MARK: - Start Motion Updates
    func startMotionUpdates() {
        motionManager.deviceMotionUpdateInterval = 0.05
        // --- Begin Patch: Start persistent runtime session for background shake detection ---
        runtimeSession?.invalidate()
        runtimeSession = WKExtendedRuntimeSession()
        runtimeSession?.delegate = self
        runtimeSession?.start()
        print("[Runtime] Persistent session started for shake detection.")
        // --- End Patch ---
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] (data, error) in
            guard let self = self, let motion = data else { return }
            // No longer stop updates if app is inactive; just skip haptics/commands inside handlers.
            if !self.isAppActive {
                // Still read motion data but don't trigger haptics or send commands
            }

            self.currentPitch = motion.attitude.pitch

            if self.volumeAdjustmentInProgress { return }

            let userAccel = motion.userAcceleration
            let magnitude = sqrt(userAccel.x * userAccel.x + userAccel.y * userAccel.y + userAccel.z * userAccel.z)

            // Shake threshold depends on shake sensitivity
            let baseThreshold = 2.2
            let sensitivityAdjusted = baseThreshold - (Double(self.shakeSensitivity) * 0.4)
            if magnitude > sensitivityAdjusted {
                self.handleShakeGesture()
            }
        }
    }

    func handleShakeGesture() {
        // Print active shake sensitivity and type for debugging
        print("[Shake] Sensitivity: \(shakeSensitivity), Type: \(shakeType == 1 ? "Triple" : "Double")")
        if !isAppActive {
            print("[Shake] Detected shake while inactive — ignoring haptics and commands.")
        }
        let now = Date()

        guard let currentZ = motionManager.deviceMotion?.gravity.z,
              let down = wristDownGravityZ,
              let view = viewingGravityZ else {
            print("[Shake] Could not get gravityZ or calibration values")
            return
        }
        let lower = min(down, view)
        let upper = max(down, view)
        let range = upper - lower
        if range <= 0 {
            print("[Shake] Invalid calibration range (range <= 0)")
            return
        }
        let percent = 1.0 - ((currentZ - lower) / range)
        print("[Shake] currentGravityZ: \(currentZ), wristDownGravityZ: \(down), viewingGravityZ: \(view)")
        print("[Shake] Calculated wrist height percent: \(percent * 100)%")

        let shakeInterval: TimeInterval = 0.7
        let cooldownInterval: TimeInterval = 2.0
        let requiredShakes = (shakeType == 1 ? 3 : 2)

        if volumeAdjustmentInProgress { return }

        // Prevent rapid re-triggers (cooldown)
        if let lastCooldown = lastShakeTime, now.timeIntervalSince(lastCooldown) < cooldownInterval {
            print("[Shake] Shake cooldown active")
            return
        }

        // Only count shakes if wrist is in valid height
        if percent < 0.25 {
            print("[Shake] Below 25% threshold")
            // Reset shakeCount if not in valid zone
            shakeCount = 0
            lastShakeDetectedTime = nil
            return
        }

        if let last = lastShakeDetectedTime, now.timeIntervalSince(last) < shakeInterval {
            // Consecutive shake
            shakeCount += 1
            print("[Shake] Detected shake \(shakeCount)/\(requiredShakes)")
            lastShakeDetectedTime = now
        } else {
            // Too much time since last shake, reset counter
            shakeCount = 1
            print("[Shake] First shake detected, waiting for \(requiredShakes == 3 ? "triple" : "double")-shake")
            lastShakeDetectedTime = now
        }

        if shakeCount >= requiredShakes {
            print("[Shake] Required shake count met (\(requiredShakes)), triggering volume control")
            shakeCount = 0
            lastShakeTime = now
            lastShakeDetectedTime = nil
            if isAppActive {
                WKInterfaceDevice.current().play(.start)
                self.startVolumeControlSession()
            }
        }
    }

    // MARK: - Relative Yaw-based Volume Control
    private func confirmVolumeSelection(finalVolume: Int, timer: Timer?) {
        self.sendVolumeToPhone(finalVolume)
        self.lastSentVolume = finalVolume
        // Stronger confirmation haptic: notification, then success after short delay
        WKInterfaceDevice.current().play(.notification)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            WKInterfaceDevice.current().play(.success)
        }
        self.volumeAdjustmentInProgress = false
        self.isVolumeControlActive = false
        self.showVolumeView = false
        timer?.invalidate()
        // Cooldown
        self.lastShakeTime = Date()
        // End the extended runtime session
        runtimeSession?.invalidate()
        print("[Runtime] Extended runtime session ended.")
    }

    func startVolumeControlSession() {
        self.volumeAdjustmentInProgress = true
        self.isVolumeControlActive = true
        self.showVolumeView = true
        // Start the extended runtime session to keep screen awake
        runtimeSession?.invalidate()
        runtimeSession = WKExtendedRuntimeSession()
        runtimeSession?.delegate = self
        runtimeSession?.start()
        print("[Runtime] Extended runtime session started.")
        // Capture the current pitch as the baseline for this session (no longer used for offset)
        if let motion = self.motionManager.deviceMotion {
            self.sessionBaselinePitch = motion.attitude.pitch
            print("Session baseline pitch: \(self.sessionBaselinePitch!)")
        }
        WKInterfaceDevice.current().play(.start)

        let minVolume: Int = 0
        let maxVolume: Int = 85
        var lastSentVolume: Int = self.lastSentVolume >= 0 ? self.lastSentVolume : 50
        self.lastSentVolume = lastSentVolume

        // Haptic feedback detents every 5%
        var lastHapticDetent: Int = (lastSentVolume * 100 / maxVolume) / 5

        // For inactivity detection
        var lastSignificantMotionTime = Date()
        let inactivityTimeout: TimeInterval = 1.5

        // For periodic sending
        var lastSendTime = Date()
        let sendInterval: TimeInterval = 0.2

        // Steady-hold confirmation fallback
        var lastSteadyVolume: Int = lastSentVolume
        var steadyStartTime: Date? = nil
        let steadyHoldDuration: TimeInterval = 0.6
        var selectionConfirmed = false

        // Track session start time for fallback timeout
        let sessionStartTime = Date()
        // Preserve initial phone volume for possible revert
        let startInitialPhoneVolume = self.initialPhoneVolume

        // Manual double-pinch confirmation logic variables
        var lastPinchTimeSession: Date? = nil

        // Timer for periodic updates
        let timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] timer in
            guard let self = self else { timer.invalidate(); return }
            if !self.isVolumeControlActive {
                timer.invalidate()
                return
            }
            guard let motion = self.motionManager.deviceMotion else { return }

            let currentPitch = motion.attitude.pitch
            guard let mapped = self.mapToVolume(currentPitch) else { return }
            let volume = min(max(Int((Double(mapped) / 100.0) * Double(maxVolume)), minVolume), maxVolume)

            if abs(volume - lastSentVolume) > 0 {
                lastSignificantMotionTime = Date()
            }

            guard self.isVolumeControlActive else { return }
            if volume != lastSentVolume && Date().timeIntervalSince(lastSendTime) > sendInterval {
                self.sendVolumeToPhone(volume)
                self.lastSentVolume = volume
                lastSentVolume = volume
                lastSendTime = Date()
            }

            let percent = Int((Double(volume) / Double(maxVolume) * 100.0).rounded())
            let detent = percent / 5
            if detent != lastHapticDetent {
                if detent > lastHapticDetent {
                    WKInterfaceDevice.current().play(.directionUp)
                } else {
                    WKInterfaceDevice.current().play(.directionDown)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    WKInterfaceDevice.current().play(.click)
                }
                lastHapticDetent = detent
            }

            if self.isVolumeControlActive {
                if let lastPinch = self.lastPinchTime {
                    let now = Date()
                    if let lastPinchSession = lastPinchTimeSession {
                        if now.timeIntervalSince(lastPinchSession) < self.doublePinchInterval {
                            if !selectionConfirmed {
                                selectionConfirmed = true
                                WKInterfaceDevice.current().play(.notification)
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                    WKInterfaceDevice.current().play(.success)
                                }
                                self.confirmVolumeSelection(finalVolume: volume, timer: timer)
                                self.volumeAdjustmentInProgress = false
                                self.isVolumeControlActive = false
                                self.showVolumeView = false
                                self.lastPinchTime = nil
                                lastPinchTimeSession = nil
                                timer.invalidate()
                                return
                            }
                        } else {
                            lastPinchTimeSession = now
                            WKInterfaceDevice.current().play(.click)
                        }
                    } else {
                        lastPinchTimeSession = now
                        WKInterfaceDevice.current().play(.click)
                    }
                    self.lastPinchTime = nil
                }
            }

            if volume == lastSteadyVolume {
                if steadyStartTime == nil {
                    steadyStartTime = Date()
                } else if !selectionConfirmed, let start = steadyStartTime, Date().timeIntervalSince(start) >= steadyHoldDuration {
                    selectionConfirmed = true
                    self.confirmVolumeSelection(finalVolume: volume, timer: timer)
                    self.volumeAdjustmentInProgress = false
                    self.isVolumeControlActive = false
                    self.showVolumeView = false
                    self.lastPinchTime = nil
                    lastPinchTimeSession = nil
                    timer.invalidate()
                    return
                }
            } else {
                lastSteadyVolume = volume
                steadyStartTime = Date()
                selectionConfirmed = false
            }

            if Date().timeIntervalSince(lastSignificantMotionTime) > inactivityTimeout {
                self.volumeAdjustmentInProgress = false
                self.isVolumeControlActive = false
                self.showVolumeView = false
                self.sendVolumeToPhone(volume)
                self.lastSentVolume = volume
                WKInterfaceDevice.current().play(.stop)
                self.lastPinchTime = nil
                lastPinchTimeSession = nil
                timer.invalidate()
                return
            }

            if !selectionConfirmed && Date().timeIntervalSince(sessionStartTime) > 6.0 {
                self.sendVolumeToPhone(startInitialPhoneVolume)
                self.lastSentVolume = startInitialPhoneVolume
                self.volumeAdjustmentInProgress = false
                self.isVolumeControlActive = false
                self.showVolumeView = false
                WKInterfaceDevice.current().play(.failure)
                self.lastShakeTime = Date()
                self.lastPinchTime = nil
                lastPinchTimeSession = nil
                timer.invalidate()
                return
            }
        }
    }

    func sendVolumeToPhone(_ volume: Int) {
        guard isAppActive, let session = session, session.isReachable else { return }
        let pitchString = currentPitch != nil ? String(format: "%.3f", currentPitch!) : "nil"
        print("Sending volume to phone: \(volume) (pitch: \(pitchString))")
        let message: [String: Any] = ["setVolume": volume]
        session.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }

    func stopMotionUpdates() {
        motionManager.stopGyroUpdates()
        motionManager.stopAccelerometerUpdates()
        volumeControlTimer?.invalidate()
        volumeControlTimer = nil
    }
    
    // MARK: - Shake Detection
    private func detectShake(_ acceleration: CMAcceleration) {
        let magnitude = sqrt(acceleration.x * acceleration.x + acceleration.y * acceleration.y + acceleration.z * acceleration.z)
        if magnitude > 3.5 && !isVolumeControlActive {
            WKInterfaceDevice.current().play(.directionUp)
            startVolumeControl()
            showVolumeView = true
            lastRotationTimestamp = Date()
        }
    }
    
    // MARK: - Actions
    func togglePlayPause() {
        isPlaying.toggle()
        WKInterfaceDevice.current().play(.click)
        sendCommand(isPlaying ? "play" : "pause")
    }
    
    func setPointA() {
        calibrationStep = 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if let currentPitch = self.currentPitch {
                self.pointA = currentPitch
                print("setPointA() called — pitch: \(self.pointA!)")
                // Save pointA to UserDefaults
                UserDefaults.standard.set(self.pointA, forKey: "pointA")
                UserDefaults.standard.synchronize()
                // Save wristDownGravityZ and viewingGravityZ if present
                if let wristDown = self.wristDownGravityZ {
                    UserDefaults.standard.set(wristDown, forKey: "wristDownGravityZ")
                }
                if let viewing = self.viewingGravityZ {
                    UserDefaults.standard.set(viewing, forKey: "viewingGravityZ")
                }
                UserDefaults.standard.synchronize()
                self.calibrationStep = 2
                WKInterfaceDevice.current().play(.success)
            } else {
                print("setPointA() failed — currentPitch is nil")
            }
        }
    }

    func setPointB() {
        guard calibrationStep == 2 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if let currentPitch = self.currentPitch {
                self.pointB = currentPitch
                print("setPointB() called — pitch: \(self.pointB!)")
                // Save pointB to UserDefaults
                UserDefaults.standard.set(self.pointB, forKey: "pointB")
                UserDefaults.standard.synchronize()
                // Save wristDownGravityZ and viewingGravityZ if present
                if let wristDown = self.wristDownGravityZ {
                    UserDefaults.standard.set(wristDown, forKey: "wristDownGravityZ")
                }
                if let viewing = self.viewingGravityZ {
                    UserDefaults.standard.set(viewing, forKey: "viewingGravityZ")
                }
                UserDefaults.standard.synchronize()
                self.calibrationStep = 3
                WKInterfaceDevice.current().play(.success)
            } else {
                print("setPointB() failed — currentPitch is nil")
            }
        }
    }
    
    private func mapToVolume(_ current: Double) -> Int? {
        guard let a = pointA, let b = pointB else { return nil }
        // Handle direction automatically
        let (minPitch, maxPitch) = a < b ? (a, b) : (b, a)
        let range = maxPitch - minPitch
        guard range != 0 else { return 0 }

        var normalized = (current - minPitch) / range
        // If A is actually greater than B, invert the mapping
        if a > b {
            normalized = 1.0 - normalized
        }
        let clamped = min(max(normalized, 0.0), 1.0)
        let smoothed = clamped * 0.9
        let volume = Int(round(smoothed * 100))
        return volume
    }
    
    public func sendCommand(_ command: String) {
        guard isAppActive, let session = session else { return }

        if session.isReachable {
            session.sendMessage(["command": command], replyHandler: { [weak self] reply in
                self?.processIncomingMessage(reply)
            }, errorHandler: { error in
                print("WCSession sendMessage error: \(error.localizedDescription)")
                try? session.updateApplicationContext(["command": command])
            })
            queuedCommand = nil
        } else {
            try? session.updateApplicationContext(["command": command])
            queuedCommand = command
        }
    }
    
    private func processIncomingMessage(_ message: [String: Any]) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            if let title = message["title"] as? String {
                self.trackName = title
            }
            if let artist = message["artist"] as? String {
                self.artistName = artist
            }
            if let isPlaying = message["isPlaying"] as? Bool {
                self.isPlaying = isPlaying
            }
            if let currentTime = message["currentTime"] as? Double,
               let duration = message["duration"] as? Double, duration > 0 {
                self.progress = currentTime / duration
                self.duration = duration
            }
            if let artworkString = message["artworkData"] as? String,
               let data = Data(base64Encoded: artworkString) {
                self.artworkData = data
            }
        }
    }

    // MARK: - WCSessionDelegate
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard isAppActive else { return }
        if let error = error {
            print("WCSession activation failed: \(error.localizedDescription)")
        } else {
            print("WCSession activated: state=\(activationState.rawValue), reachable=\(session.isReachable)")
        }
        // On watch app launch, request current track info from iPhone
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if session.isReachable {
                print("[Watch] Auto request current track on launch")
                session.sendMessage(["action": "getCurrentTrack"], replyHandler: nil, errorHandler: nil)
            }
        }
        guard session.isReachable else { return }
        session.sendMessage(["request": "status"], replyHandler: { [weak self] reply in
            self?.processIncomingMessage(reply)
        }, errorHandler: { error in
            print("Status request failed: \(error.localizedDescription)")
        })
        // --- Continuous sync ping to iPhone every few seconds ---
        Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { _ in
            if session.isReachable {
                session.sendMessage(["action": "getCurrentTrack"], replyHandler: nil, errorHandler: nil)
            }
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        guard isAppActive else { return }
        print("WCSession reachability changed: \(session.isReachable)")
        // --- Begin Patch: Auto-request current track when session becomes reachable ---
        if session.isReachable {
            print("[Watch] Reachable — auto requesting current track")
            session.sendMessage(["action": "getCurrentTrack"], replyHandler: nil, errorHandler: { error in
                print("[Watch] Auto request failed: \(error.localizedDescription)")
            })
            Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { _ in
                if session.isReachable {
                    session.sendMessage(["action": "getCurrentTrack"], replyHandler: nil, errorHandler: nil)
                }
            }
        }
        // --- End Patch ---
        if session.isReachable, let command = queuedCommand {
            sendCommand(command)
            queuedCommand = nil
        }
        guard session.isReachable else { return }
        session.sendMessage(["request": "status"], replyHandler: { [weak self] reply in
            self?.processIncomingMessage(reply)
        }, errorHandler: { error in
            print("Status request (reachability) failed: \(error.localizedDescription)")
        })
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String : Any]) {
        guard isAppActive else { return }
        print("Received application context: \(applicationContext)")
        DispatchQueue.main.async {
            if let title = applicationContext["title"] as? String {
                self.trackName = title
            }
            if let artist = applicationContext["artist"] as? String {
                self.artistName = artist
            }
            if let isPlaying = applicationContext["isPlaying"] as? Bool {
                self.isPlaying = isPlaying
            }
            if let currentTime = applicationContext["currentTime"] as? Double,
               let duration = applicationContext["duration"] as? Double, duration > 0 {
                self.progress = currentTime / duration
                self.duration = duration
            }
            if let artworkString = applicationContext["artworkData"] as? String,
               let data = Data(base64Encoded: artworkString) {
                self.artworkData = data
            }
        }
    }


    func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        guard isAppActive else { return }
        if let action = message["action"] as? String, action == "startRecalibration" {
            print("[Watch] startRecalibration (no-reply) received")
            NotificationCenter.default.post(name: NSNotification.Name("StartCalibration"), object: nil)
            return
        }
        DispatchQueue.main.async {
            if let title = message["title"] as? String {
                self.trackName = title
            }
            if let artist = message["artist"] as? String {
                self.artistName = artist
            }
            if let isPlaying = message["isPlaying"] as? Bool {
                self.isPlaying = isPlaying
            }
            if let currentTime = message["currentTime"] as? Double,
               let duration = message["duration"] as? Double, duration > 0 {
                self.progress = currentTime / duration
                self.duration = duration
            }
            if let artworkString = message["artworkData"] as? String,
               let data = Data(base64Encoded: artworkString) {
                self.artworkData = data
            }
            // ---- Handle shake configuration keys from iPhone ----
            if let newSensitivity = message["shakeSensitivity"] as? Int {
                UserDefaults.standard.set(newSensitivity, forKey: "shakeSensitivity")
                print("[Watch] Updated shake sensitivity → \(newSensitivity)")
            }
            if let newType = message["shakeType"] as? Int {
                UserDefaults.standard.set(newType, forKey: "shakeType")
                print("[Watch] Updated shake type → \(newType == 1 ? "Triple" : "Double")")
            }
            // ---- End shake configuration handling ----
        }
        #if os(iOS)
        if let finalVolume = message["setVolume"] as? Float {
            DispatchQueue.main.async {
                if let slider = MPVolumeView().subviews.first(where: { $0 is UISlider }) as? UISlider {
                    slider.value = finalVolume / 100.0
                    print("System volume set to \(finalVolume)% via Watch")
                }
            }
        }
        #endif
    }
    
    func session(_ session: WCSession, didReceiveMessage message: [String : Any], replyHandler: @escaping ([String : Any]) -> Void) {
        guard isAppActive else { return }
        print("Received message (with reply) from Watch: \(message)")
        if let action = message["action"] as? String, action == "startRecalibration" {
            print("[Watch] startRecalibration (with-reply) received")
            NotificationCenter.default.post(name: NSNotification.Name("StartCalibration"), object: nil)
            replyHandler(["status": "ok"])
            return
        }
        if let command = message["command"] as? String {
            DispatchQueue.main.async {
                self.handleCommand(command)
                replyHandler(self.nowPlayingPayload())
            }
        } else if let request = message["request"] as? String, request == "status" {
            DispatchQueue.main.async {
                replyHandler(self.nowPlayingPayload())
            }
        } else {
            replyHandler(["error": "unknown_message"])
        }
    }
    
    // MARK: - Volume Control
    
    func startVolumeControl() {
        guard isAppActive else { return }
        guard calibrationStep == 3 else { return }
        print("[GestureHandler] Triggering volume slider")
        isVolumeControlActive = true
        showVolumeView = true
        if isAppActive { WKInterfaceDevice.current().play(.start) }
        print("[GestureHandler] Haptic feedback triggered")
        print("[GestureHandler] Showing VolumeView")
        lastRotationTimestamp = Date()
    }

    func stopVolumeControl() {
        guard isAppActive else { return }
        isVolumeControlActive = false
        showVolumeView = false
        if isAppActive { WKInterfaceDevice.current().play(.stop) }
        lastRotationTimestamp = nil
        // End the extended runtime session
        runtimeSession?.invalidate()
        print("[Runtime] Extended runtime session ended.")
    }
    
    func handlePinchGesture() {
        guard isAppActive else { return }
        let now = Date()
        let device = WKInterfaceDevice.current()
        if let lastTime = lastPinchTime, now.timeIntervalSince(lastTime) < doublePinchInterval {
            if isAppActive { device.play(.click) }
            if isAppActive {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    if self.isAppActive { device.play(.success) }
                }
            }
            if isVolumeControlActive {
                stopVolumeControl()
            } else {
                startVolumeControl()
            }
            lastPinchTime = nil
        } else {
            lastPinchTime = now
        }
    }
    // MARK: - Handle Commands
    private func handleCommand(_ command: String) {
        guard isAppActive else { return }
        switch command {
        case "play":
            isPlaying = true
        case "pause":
            isPlaying = false
        case "next":
            if isAppActive { WKInterfaceDevice.current().play(.success) }
        case "previous":
            if isAppActive { WKInterfaceDevice.current().play(.success) }
        default:
            if command.starts(with: "volume:") {
                let volumeString = command.replacingOccurrences(of: "volume:", with: "")
                if let volume = Int(volumeString) {
                    if isAppActive { WKInterfaceDevice.current().play(.success) }
                    guard isAppActive, session?.isReachable == true else { return }
                    let message: [String: Any] = ["setVolume": volume]
                    session?.sendMessage(message, replyHandler: nil, errorHandler: { error in
                        if self.isAppActive {
                            print("Failed to send live volume: \(error.localizedDescription)")
                        }
                    })
                } else {
                    if isAppActive { print("Invalid volume command format: \(command)") }
                }
            } else {
                if isAppActive { print("Unknown command: \(command)") }
            }
        }
    }

// MARK: - Now Playing Payload
    private func nowPlayingPayload() -> [String: Any] {
        var artworkString = ""
        if let artworkData = artworkData {
            artworkString = artworkData.base64EncodedString()
        }
        return [
            "title": trackName,
            "artist": artistName,
            "isPlaying": isPlaying,
            "currentTime": progress * duration,
            "duration": duration,
            "artworkData": artworkString
        ]
    }
}

// MARK: - WKExtendedRuntimeSessionDelegate
extension GestureHandler: WKExtendedRuntimeSessionDelegate {
    func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        print("[Runtime] Session started successfully.")
    }
    func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        print("[Runtime] Session will expire soon.")
    }
    func extendedRuntimeSession(_ extendedRuntimeSession: WKExtendedRuntimeSession, didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason, error: Error?) {
        print("[Runtime] Session invalidated — reason: \(reason.rawValue), error: \(error?.localizedDescription ?? "none")")
    }
}

