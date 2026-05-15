//
//  TutorialView.swift
//  Pinch
//
//  Created by Cole Morell on 10/15/25.
//

import SwiftUI
import WebKit
import MediaPlayer

struct TutorialView: View {
    @AppStorage("hasSeenTutorial") var hasSeenTutorial: Bool = false
    @State private var currentPage = 0
    @State private var previousPage = 0
    @AppStorage("musicAccessGranted") private var musicAccessGranted = false
    @Namespace private var animation
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color(hex: "F5F5F5")
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 0)

                ZStack {
                    ForEach(0..<pageCount) { index in
                        if currentPage == index {
                            getPageView(for: index)
                                .transition(pageTransition)
                        }
                    }
                }
                .animation(.easeInOut, value: currentPage)

                Spacer(minLength: 0)
            }
        }
        .onAppear { UITabBar.appearance().isHidden = true }
        .onDisappear {
            UITabBar.appearance().isHidden = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                NotificationCenter.default.post(name: Notification.Name("ShowWatchTutorialSheet"), object: nil)
            }
        }
    }

    var pageCount: Int {
        // Always return 4 for first-time tutorial, 3 otherwise (but keep 4 for first-time full flow)
        if !hasSeenTutorial {
            return 6 // include Access Denied (case 5)
        } else {
            return 3
        }
    }

    // Fade transition
    var pageTransition: AnyTransition {
        .asymmetric(insertion: .opacity.animation(.easeInOut), removal: .opacity.animation(.easeInOut))
    }

    @ViewBuilder
    private func getPageView(for index: Int) -> some View {
        switch index {
        case 0:
            // Meet Pinch
            let title = "Meet Pinch"
            let description = "Control your music with motion, no buttons, screens, or voice commands. Just a simple shake and a turn of your wrist. "
            TutorialPageView(
                title: title,
                description: description,
                buttonContent: {
                    Button(action: {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        previousPage = currentPage
                        withAnimation(.easeInOut) { currentPage = 1 }
                    }) {
                        Text("Continue")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(hex: "F44B00"))
                            .cornerRadius(100)
                    }
                    .padding(.horizontal, 40)
                }
            )
            .onAppear { print("Tutorial Step 0: Meet Pinch") }
        case 1:
            // Apple Music Access
            let title = "Apple Music Access"
            let description = "Pinch needs access to your Apple Music to control playback and volume seamlessly."
            TutorialPageView(
                title: title,
                description: description,
                buttonContent: {
                    Button(action: {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        requestMusicAccess()
                    }) {
                        Text("Grant Access")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(hex: "F44B00"))
                            .cornerRadius(100)
                    }
                    .padding(.horizontal, 40)
                }
            )
            .onAppear { print("Tutorial Step 1: Apple Music Access") }
        case 2:
            // How it works (with Continue + Learn More)
            let title = "How it works"
            let description = "Pinch uses your Apple Watch’s motion sensors to track your wrist movement and adjust volume accordingly."
            TutorialPageView(
                title: title,
                description: description,
                buttonContent: {
                    HStack(spacing: 16) {
                        Button(action: {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            previousPage = currentPage
                            withAnimation(.easeInOut) { currentPage = 3 }
                        }) {
                            Text("Continue")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color(hex: "F44B00"))
                                .cornerRadius(100)
                        }
                        Button(action: {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            hasSeenTutorial = true
                            withAnimation(.easeInOut(duration: 0.3)) {
                                dismiss()
                            }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                            NotificationCenter.default.post(name: Notification.Name("ShowWatchTutorialSheet"), object: nil)
                        }
                        }) {
                            Text("Learn more")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(Color(hex: "F44B00"))
                                .frame(maxWidth: .infinity)
                                .padding()
                                .overlay(
                                    RoundedRectangle(cornerRadius: 100)
                                        .stroke(Color(hex: "F44B00"), lineWidth: 2)
                                )
                        }
                    }
                    .padding(.horizontal, 40)
                }
            )
            .onAppear { print("Tutorial Step 2: How it works") }
        case 3:
            // You're all set
            let title = "You're all set"
            let description = "Make sure to download the app on your watch."
            TutorialPageView(
                title: title,
                description: description,
                buttonContent: {
                    Button(action: {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        print("Tutorial completed successfully")
                        withAnimation(.easeInOut(duration: 0.4)) {
                            hasSeenTutorial = true
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            dismiss()
                        }
                    }) {
                        Text("Complete")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(hex: "F44B00"))
                            .cornerRadius(100)
                    }
                    .padding(.horizontal, 40)
                }
            )
            .onAppear { print("Tutorial Step 3: You're all set") }
        case 5:
            let title = "Apple Music Access Needed"
            let description = """
Pinch needs Apple Music access to control playback and adjust volume.
To enable access:
1. Open your iPhone’s Settings app.
2. Scroll down and tap “Pinch.”
3. Toggle on “Media & Apple Music.”

Once access is granted, the tutorial will automatically continue.
"""
            TutorialPageView(
                title: title,
                description: description,
                buttonContent: {
                    Button(action: {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }) {
                        Text("Open Settings")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Color(hex: "F44B00"))
                            .frame(maxWidth: .infinity)
                            .padding()
                            .overlay(
                                RoundedRectangle(cornerRadius: 100)
                                    .stroke(Color(hex: "F44B00"), lineWidth: 2)
                            )
                    }
                    .padding(.horizontal, 40)
                }
            )
            .onAppear {
                print("Tutorial Step 5: Access Denied — polling for permission change")
                Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { timer in
                    let status = MPMediaLibrary.authorizationStatus()
                    if status == .authorized {
                        timer.invalidate()
                        print("Apple Music access detected after denial — continuing tutorial")
                        PhoneSessionHandler.shared.enableMusicMonitoring()
                        UserDefaults.standard.set(true, forKey: "musicAccessGranted")
                        musicAccessGranted = true
                        withAnimation(.easeInOut) { currentPage = 2 }
                    }
                }
            }
        default:
            EmptyView()
        }
    }
    
    private func requestMusicAccess() {
        print("Requesting Apple Music authorization...")
        MPMediaLibrary.requestAuthorization { status in
            DispatchQueue.main.async {
                if status == .authorized {
                    print("Apple Music access granted")
                    PhoneSessionHandler.shared.enableMusicMonitoring()
                    UserDefaults.standard.set(true, forKey: "musicAccessGranted")
                    musicAccessGranted = true
                    hasSeenTutorial = false
                    previousPage = currentPage
                    // After Apple Music access, transition to How it works (2)
                    withAnimation(.easeInOut) { currentPage = 2 }
                    print("Transitioned to page \(currentPage)")
                } else {
                    print("Apple Music access denied")
                    previousPage = currentPage
                    withAnimation(.easeInOut) { currentPage = 5 }
                    print("Transitioned to page \(currentPage)")
                }
            }
        }
    }
}

// MARK: - TutorialViewLite: simplified tutorial without Apple Music access

struct TutorialViewLite: View {
    @State private var currentPage = 0
    @State private var previousPage = 0
    @Namespace private var animation
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color(hex: "F5F5F5")
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 0)

                ZStack {
                    ForEach(0..<pageCount) { index in
                        if currentPage == index {
                            getPageView(for: index)
                                .transition(pageTransition)
                        }
                    }
                }
                .animation(.easeInOut, value: currentPage)

                Spacer(minLength: 0)
            }
        }
        .onAppear { UITabBar.appearance().isHidden = true }
        .onDisappear { UITabBar.appearance().isHidden = false }
    }

    var pageCount: Int {
        return 3
    }

    // Fade transition
    var pageTransition: AnyTransition {
        .asymmetric(insertion: .opacity.animation(.easeInOut), removal: .opacity.animation(.easeInOut))
    }

    @ViewBuilder
    private func getPageView(for index: Int) -> some View {
        switch index {
        case 0:
            let title = "Meet Pinch"
            let description = "Control your music with motion, no buttons, screens, or voice commands. Just a simple shake and a turn of your wrist. "
            TutorialPageView(
                title: title,
                description: description,
                buttonContent: {
                    Button(action: {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        previousPage = currentPage
                        withAnimation(.easeInOut) { currentPage = 1 }
                    }) {
                        Text("Continue")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(hex: "F44B00"))
                            .cornerRadius(100)
                    }
                    .padding(.horizontal, 40)
                }
            )
            .onAppear { print("Tutorial Step 0: Meet Pinch") }
        case 1:
            let title = "How it works"
            let description = "Pinch uses your Apple Watch’s motion sensors to track your wrist movement and adjust volume accordingly."
            TutorialPageView(
                title: title,
                description: description,
                buttonContent: {
                    Button(action: {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        previousPage = currentPage
                        withAnimation(.easeInOut) { currentPage = 2 }
                    }) {
                        Text("Continue")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(hex: "F44B00"))
                            .cornerRadius(100)
                    }
                    .padding(.horizontal, 40)
                }
            )
            .onAppear { print("Tutorial Step 2: How it works") }
        case 2:
            let title = "You're all set"
            let description = "Make sure to download the app on your watch."
            TutorialPageView(
                title: title,
                description: description,
                buttonContent: {
                    Button(action: {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        dismiss()
                    }) {
                        Text("Complete")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(hex: "F44B00"))
                            .cornerRadius(100)
                    }
                    .padding(.horizontal, 40)
                }
            )
            .onAppear { print("Tutorial Step 3: You're all set") }
        default:
            EmptyView()
        }
    }
}

// MARK: - Single Page Component

struct TutorialPageView<Content: View>: View {
    var title: String
    var description: String
    var buttonContent: () -> Content

    var body: some View {
        GeometryReader { geometry in
            VStack {
                Spacer()
                VStack(spacing: 20) {
                    Text(title)
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.black)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(description)
                        .font(.system(size: 17))
                        .foregroundColor(.black.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 24)
                VStack(spacing: 0) {
                    buttonContent()
                }
                Spacer()
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}
