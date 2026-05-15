//
//  pinch_iOSApp.swift
//  pinch iOS
//
//  Created by Cole Morell on 10/8/25.
//

import SwiftUI
import MediaPlayer

struct SplashView: View {
    var body: some View {
        ZStack {
            Color(hex: "#F44B00")
                .ignoresSafeArea()
            Image("pinch-white-horizontal")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 200, maxHeight: 100)
                .offset(y: -30)
        }
    }
}

@main
struct pinch_iOSApp: App {
    @State private var showSplash = true
    @AppStorage("hasLaunchedBefore") private var hasLaunchedBefore = false
    @State private var showTutorial = false
    @AppStorage("musicAccessGranted") private var musicAccessGranted = false
    @AppStorage("hasSeenTutorial") private var hasSeenTutorial = false

    private let phoneHandler = PhoneSessionHandler.shared

    var body: some Scene {
        WindowGroup {
            if showSplash {
                SplashView()
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            withAnimation {
                                showSplash = false
                            }
                            if !hasLaunchedBefore {
                                hasLaunchedBefore = true
                                withAnimation {
                                    showTutorial = true
                                }
                            }
                        }
                    }
            } else if showTutorial {
                TutorialView()
                    .onChange(of: hasSeenTutorial) { done in
                        if done {
                            withAnimation {
                                showTutorial = false
                            }
                        }
                    }
            } else if musicAccessGranted {
                HomeView()
                    .task {
                        phoneHandler.start()
                    }
            } else {
                TutorialView()
            }
        }
    }
}
