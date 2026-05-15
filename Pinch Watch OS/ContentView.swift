//
//  ContentView.swift
//  Pinch Watch App
//

import SwiftUI
import WatchKit
import WatchConnectivity

struct ContentView: View {
    @StateObject private var gestureHandler = GestureHandler()
    @State private var playTapped = false
    @State private var skipTapped = false
    @State private var backTapped = false
    @State private var showCalibrate = false
    @State private var isGlobalScrollPaused = false
    @State private var pingTimer: Timer?

    var body: some View {
        NavigationView {
            let screenWidth = WKInterfaceDevice.current().screenBounds.width
            let artworkSize: CGFloat = screenWidth < 170 ? 70 : 90
            let playButtonSize: CGFloat = screenWidth < 170 ? 40 : 48
            let sideButtonSize: CGFloat = screenWidth < 170 ? 32 : 38
            let iconSize: CGFloat = screenWidth < 170 ? 16 : 20
            let topPadding: CGFloat = 8

            ZStack(alignment: .top) {
                // Blurred background image with black overlay
                if let data = gestureHandler.artworkData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .ignoresSafeArea()
                        .blur(radius: 30)
                        .overlay(
                            Rectangle()
                                .fill(Color.black.opacity(0.2))
                                .ignoresSafeArea()
                        )
                } else {
                    Image("pinch-default")
                        .resizable()
                        .scaledToFill()
                        .ignoresSafeArea()
                        .blur(radius: 30)
                        .overlay(
                            Rectangle()
                                .fill(Color.black.opacity(0.2))
                                .ignoresSafeArea()
                        )
                }

                VStack(alignment: .center, spacing: 8) {
                    ZStack {
                        if let data = gestureHandler.artworkData,
                           let uiImage = UIImage(data: data) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFit()
                                .frame(width: artworkSize, height: artworkSize)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .transition(.opacity)
                        } else {
                            Image("pinch-default")
                                .resizable()
                                .scaledToFit()
                                .frame(width: artworkSize, height: artworkSize)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .opacity(0.5)
                        }
                    }
                    .padding(.top, topPadding + 18) // Move cover art further down

                    GeometryReader { geo in
                        let titleText = gestureHandler.trackName.isEmpty ? "Not Playing" : gestureHandler.trackName
                        Text(titleText)
                            .font(.system(size: 16, weight: .bold, design: .default))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .modifier(MarqueeText(
                                speed: 0.02,
                                delay: 2.0,
                                containerWidth: geo.size.width,
                                textContent: titleText,
                                characterLimitTitle: 20,
                                characterLimitArtist: 25,
                                isGlobalScrollPaused: $isGlobalScrollPaused
                            ))
                            .frame(width: geo.size.width, alignment: .center)
                    }
                    .frame(height: 16)
                    .padding(.top, 6)
                    .padding(.bottom, -2)

                    GeometryReader { geo in
                        let artistText = gestureHandler.artistName.isEmpty ? " " : gestureHandler.artistName
                        Text(artistText)
                            .font(.system(size: 12, weight: .regular, design: .default))
                            .foregroundColor(.white.opacity(0.5))
                            .multilineTextAlignment(.center)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .modifier(MarqueeText(
                                speed: 0.02,
                                delay: 2.0,
                                containerWidth: geo.size.width,
                                textContent: artistText,
                                characterLimitTitle: 20,
                                characterLimitArtist: 25,
                                isGlobalScrollPaused: $isGlobalScrollPaused
                            ))
                            .frame(width: geo.size.width, alignment: .center)
                            .padding(.top, screenWidth < 170 ? -4 : -2) // Reduce space above artist name
                    }
                    .frame(height: 16)
                    .padding(.bottom, -4)

                    HStack {
                        Spacer()
                        ZStack {
                            HStack(spacing: 64) {
                                backButton
                                skipButton
                            }
                            playButton
                        }
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, screenWidth < 170 ? 4 : 8) // Move buttons upward
                }
                .padding(.top, 0)
                .frame(maxWidth: .infinity, alignment: .center)

                ZStack {
                    if gestureHandler.showVolumeView {
                        Color.black.opacity(0.4)
                            .ignoresSafeArea()
                            .transition(.opacity)
                        VolumeView(gestureHandler: gestureHandler)
                            .transition(.move(edge: .bottom))
                    }
                }
                .animation(.easeInOut(duration: 0.3), value: gestureHandler.showVolumeView)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .ignoresSafeArea()
        }
        .onAppear {
            if WCSession.isSupported() {
                let session = WCSession.default
                session.delegate = gestureHandler
                session.activate()
                // Request current song info when watch app opens (separate from calibration logic, runs once)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    if WCSession.default.isReachable {
                        WCSession.default.sendMessage(["action": "getCurrentTrack"], replyHandler: nil, errorHandler: nil)
                    }
                }
            }

            // Automatically open calibration view if no calibration data in UserDefaults,
            // but wait until after the UI has fully loaded so NavigationView hierarchy is ready.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                let hasWristDown = UserDefaults.standard.object(forKey: "wristDownGravityZ") != nil
                let hasViewing = UserDefaults.standard.object(forKey: "viewingGravityZ") != nil
                if !hasWristDown || !hasViewing {
                    print("[AutoCalibrate] Missing calibration data — opening CalibrateView.")
                    self.showCalibrate = true
                } else {
                    print("[AutoCalibrate] Calibration data found — skipping.")
                }
            }

            // --- Frequent ping timer to fetch current track info ---
            pingTimer?.invalidate()
            pingTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { _ in
                if WCSession.default.isReachable {
                    WCSession.default.sendMessage(["action": "getCurrentTrack"], replyHandler: nil, errorHandler: nil)
                } else {
                    // As a fallback, try updating application context (non-immediate but keeps state in sync)
                    do {
                        try WCSession.default.updateApplicationContext(["action": "getCurrentTrack"])
                    } catch {
                        // Ignore errors; session may not be fully active yet
                    }
                }
            }
        }
        .sheet(isPresented: $showCalibrate) {
            CalibrateView(gestureHandler: gestureHandler)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("StartCalibration"))) { _ in
            self.showCalibrate = true
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("UpdateTrackTitle"))) { notification in
            if let title = notification.object as? String {
                gestureHandler.trackName = title
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("UpdateTrackArtist"))) { notification in
            if let artist = notification.object as? String {
                gestureHandler.artistName = artist
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("UpdatePlaybackState"))) { notification in
            if let isPlaying = notification.object as? Bool {
                gestureHandler.isPlaying = isPlaying
            }
        }
        .onDisappear {
            pingTimer?.invalidate()
            pingTimer = nil
        }
    }
}

// MARK: - Watch Session Handler

class WatchSessionHandler: NSObject, WCSessionDelegate {
    static let shared = WatchSessionHandler()
    var onStartRecalibration: (() -> Void)?

#if swift(>=5.0)
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        if let action = message["action"] as? String, action == "startRecalibration" {
            onStartRecalibration?()
        }
    }
    // Handle messages with reply handler (for calibration trigger from iPhone)
    func session(_ session: WCSession, didReceiveMessage message: [String : Any], replyHandler: @escaping ([String : Any]) -> Void) {
        if let action = message["action"] as? String, action == "startRecalibration" {
            print("[Watch] Received startRecalibration message from iPhone.")
            DispatchQueue.main.async {
                self.onStartRecalibration?()
            }
            replyHandler(["status": "ok"])
        } else {
            replyHandler(["status": "unknown"])
        }
    }
    // Handle receiving application context from iPhone
    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String : Any]) {
        print("[Watch] Received application context: \(applicationContext)")
        DispatchQueue.main.async {
            if let title = applicationContext["title"] as? String {
                NotificationCenter.default.post(name: Notification.Name("UpdateTrackTitle"), object: title)
            }
            if let artist = applicationContext["artist"] as? String {
                NotificationCenter.default.post(name: Notification.Name("UpdateTrackArtist"), object: artist)
            }
            if let isPlaying = applicationContext["isPlaying"] as? Bool {
                NotificationCenter.default.post(name: Notification.Name("UpdatePlaybackState"), object: isPlaying)
            }
        }
    }
#endif
#if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) {}
#endif
}

#Preview {
    ContentView()
}


// MARK: - MarqueeText Modifier

/// MarqueeText: A robust SwiftUI ViewModifier for scrolling long text horizontally with coordinated pause/resume logic and fade edges.
struct MarqueeText: ViewModifier {
    var speed: Double
    var delay: Double
    var containerWidth: CGFloat
    var textContent: String
    var characterLimitTitle: Int = 20
    var characterLimitArtist: Int = 25
    @Binding var isGlobalScrollPaused: Bool

    @State private var textWidth: CGFloat = 0
    @State private var animOffset: CGFloat = 0
    @State private var isAnimating = false
    @State private var opacity: Double = 0

    private let gap: CGFloat = 40
    private let leftPaddingOffset: CGFloat = 16
    // Shared static state for coordination
    private static var marqueesAtLeft: Int = 0
    private static var isWaiting: Bool = false

    func body(content: Content) -> some View {
        GeometryReader { geo in
            let limit = min(characterLimitTitle, characterLimitArtist)
            // Use text width for overflow, but fallback to character count for fast check
            if textContent.count <= limit {
                HStack {
                    Spacer()
                    content
                    Spacer()
                }
                .frame(width: geo.size.width, alignment: .center)
                .opacity(1)
            } else {
                HStack(spacing: gap) {
                    content
                        .background(
                            GeometryReader { textGeo in
                                Color.clear
                                    .onAppear {
                                        textWidth = textGeo.size.width
                                        animOffset = 0
                                        withAnimation(.easeIn(duration: 0.25)) {
                                            opacity = 1
                                        }
                                        startScrollIfNeeded()
                                    }
                                    .onChange(of: textContent) { _ in
                                        // Reset animation on text change
                                        opacity = 0
                                        animOffset = 0
                                        isAnimating = false
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                                            withAnimation(.easeIn(duration: 0.25)) {
                                                opacity = 1
                                            }
                                            startScrollIfNeeded()
                                        }
                                    }
                            }
                        )
                    content
                }
                .offset(x: animOffset)
                .opacity(opacity)
                .frame(width: geo.size.width, alignment: .leading)
                .mask(
                    LinearGradient(
                        gradient: Gradient(stops: [
                            .init(color: Color.black.opacity(0.0), location: 0.0),
                            .init(color: Color.black.opacity(0.9), location: 0.08),
                            .init(color: Color.black.opacity(0.9), location: 0.92),
                            .init(color: Color.black.opacity(0.0), location: 1.0)
                        ]),
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
            }
        }
        .onAppear {
            NotificationCenter.default.addObserver(forName: NSNotification.Name("MarqueeReachedLeftEdge"), object: nil, queue: .main) { _ in
                handleLeftEdgeNotification()
            }
            NotificationCenter.default.addObserver(forName: NSNotification.Name("MarqueeResume"), object: nil, queue: .main) { _ in
                resumeScroll()
            }
        }
        .onDisappear {
            NotificationCenter.default.removeObserver(self, name: NSNotification.Name("MarqueeReachedLeftEdge"), object: nil)
            NotificationCenter.default.removeObserver(self, name: NSNotification.Name("MarqueeResume"), object: nil)
        }
    }

    private func startScrollIfNeeded() {
        let limit = min(characterLimitTitle, characterLimitArtist)
        guard textContent.count > limit else {
            animOffset = 0
            isAnimating = false
            return
        }
        guard !isAnimating, textWidth > 0 else { return }
        isAnimating = true
        animOffset = 0
        let totalDistance = textWidth + gap
        let duration = Double(totalDistance) * speed
        scrollStep(totalDistance: totalDistance, duration: duration)
    }

    private func scrollStep(totalDistance: CGFloat, duration: Double) {
        guard !isGlobalScrollPaused else { return }
        withAnimation(.linear(duration: duration)) {
            animOffset = -(totalDistance - leftPaddingOffset)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            pauseAtLeftEdge(totalDistance: totalDistance, duration: duration)
        }
    }

    private func pauseAtLeftEdge(totalDistance: CGFloat, duration: Double) {
        NotificationCenter.default.post(name: NSNotification.Name("MarqueeReachedLeftEdge"), object: nil)
        // Resume will be handled by handleLeftEdgeNotification
    }

    private func handleLeftEdgeNotification() {
        Self.marqueesAtLeft += 1
        if Self.marqueesAtLeft == 2 && !Self.isWaiting {
            Self.isWaiting = true
            isGlobalScrollPaused = true
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                isGlobalScrollPaused = false
                Self.marqueesAtLeft = 0
                Self.isWaiting = false
                NotificationCenter.default.post(name: NSNotification.Name("MarqueeResume"), object: nil)
            }
        }
    }

    private func resumeScroll() {
        let totalDistance = textWidth + gap
        let duration = Double(totalDistance) * speed
        animOffset = 0
        guard !isGlobalScrollPaused else { return }
        withAnimation(.linear(duration: duration)) {
            animOffset = -(totalDistance - leftPaddingOffset)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            pauseAtLeftEdge(totalDistance: totalDistance, duration: duration)
        }
    }
}


// MARK: - Button Views for Playback Controls
extension ContentView {
    private var backButton: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(self.backTapped ? 0.2 : 0.1))
                .frame(width: WKInterfaceDevice.current().screenBounds.width < 170 ? 32 : 38, height: WKInterfaceDevice.current().screenBounds.width < 170 ? 32 : 38)
            Image("back-1-white")
                .resizable()
                .scaledToFit()
                .frame(width: WKInterfaceDevice.current().screenBounds.width < 170 ? 16 : 20, height: WKInterfaceDevice.current().screenBounds.width < 170 ? 16 : 20)
        }
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.1)) { self.backTapped = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                withAnimation(.easeInOut(duration: 0.2)) { self.backTapped = false }
            }
            self.gestureHandler.sendCommand("previous")
        }
    }

    private var playButton: some View {
        Button(action: {
            withAnimation(.easeInOut(duration: 0.1)) { self.playTapped = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                withAnimation(.easeInOut(duration: 0.2)) { self.playTapped = false }
            }
            self.gestureHandler.togglePlayPause()
        }) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(self.playTapped ? 0.2 : 0.1))
                    .frame(width: WKInterfaceDevice.current().screenBounds.width < 170 ? 40 : 48, height: WKInterfaceDevice.current().screenBounds.width < 170 ? 40 : 48)
                Image(self.gestureHandler.isPlaying ? "pause-1-white" : "play-1-white")
                    .resizable()
                    .scaledToFit()
                    .frame(width: (WKInterfaceDevice.current().screenBounds.width < 170 ? 16 : 20) + 2, height: (WKInterfaceDevice.current().screenBounds.width < 170 ? 16 : 20) + 2)
            }
        }
        .buttonStyle(.plain)
        .handGestureShortcut(.primaryAction)
    }

    private var skipButton: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(self.skipTapped ? 0.2 : 0.1))
                .frame(width: WKInterfaceDevice.current().screenBounds.width < 170 ? 32 : 38, height: WKInterfaceDevice.current().screenBounds.width < 170 ? 32 : 38)
            Image("skip-1-white")
                .resizable()
                .scaledToFit()
                .frame(width: WKInterfaceDevice.current().screenBounds.width < 170 ? 16 : 20, height: WKInterfaceDevice.current().screenBounds.width < 170 ? 16 : 20)
        }
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.1)) { self.skipTapped = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                withAnimation(.easeInOut(duration: 0.2)) { self.skipTapped = false }
            }
            self.gestureHandler.sendCommand("next")
        }
    }
}

