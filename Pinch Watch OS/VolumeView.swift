//
//  VolumeView.swift
//  Pinch
//
//  Created by Cole Morell on 10/9/25.
//

import SwiftUI
import Combine
import WatchKit

struct VolumeView: View {
    @ObservedObject var gestureHandler: GestureHandler
    @State private var volume: Double = 0.5
    @State private var lastChangeDate = Date()
    @State private var timerCancellable: AnyCancellable?
    let haptic = WKInterfaceDevice.current()
    
private let background = Color.black.opacity(0.8)

var body: some View {
    ZStack {
        background
            .ignoresSafeArea()
        
        mainContent
    }
}

private var mainContent: some View {
    VStack {
        Spacer()
        VStack(spacing: 18) {
            Text("Volume: \(Int((volume * 100).rounded()))%")
                .foregroundColor(.white)
                .font(.headline)
            
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 13)
                    .fill(Color(hex: "#F44B00").opacity(0.25))
                    .frame(height: 26)
                RoundedRectangle(cornerRadius: 13)
                    .fill(Color(hex: "#F44B00"))
                    .frame(width: CGFloat(volume) * 160, height: 26)
            }
            .frame(width: 160, height: 26)
            
            Button(action: {
                print("[DEBUG] Select button tapped - sending final volume \(Int((volume * 85).rounded()))")
                gestureHandler.sendCommand("volume:\(Int((volume * 85).rounded()))")
                gestureHandler.showVolumeView = false
                gestureHandler.isVolumeControlActive = false
                gestureHandler.volumeAdjustmentInProgress = false
                haptic.play(.success)
            }) {
                Text("Select")
                    .fontWeight(.bold)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .foregroundColor(.white)
            .tint(Color(hex: "#F44B00"))
            .frame(width: 140)
            .cornerRadius(14)
            .padding(.top, 10)
            .handGestureShortcut(.primaryAction)
        }
        Spacer()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .cornerRadius(12)
    .padding()
    .onAppear {
        if let handlerVol = gestureHandler.lastSentVolume as Int?, handlerVol >= 0 {
            volume = Double(handlerVol) / 85.0
        }
        startTimer()
    }
    .onDisappear {
        timerCancellable?.cancel()
    }
    .onChange(of: gestureHandler.lastSentVolume) { newVal in
        if newVal >= 0 {
            volume = Double(newVal) / 85.0
        }
    }
    .onChange(of: volume) { _ in
        lastChangeDate = Date()
        restartTimer()
    }
}

    private func startTimer() {
        timerCancellable?.cancel()
        lastChangeDate = Date()
        timerCancellable = Timer.publish(every: 2, on: .main, in: .common)
            .autoconnect()
            .sink { _ in
                let timeSinceChange = Date().timeIntervalSince(lastChangeDate)
                if timeSinceChange >= 2 {
                    haptic.play(.success)
                    gestureHandler.sendCommand("volume:\(Int((volume * 85).rounded()))")
                    gestureHandler.showVolumeView = false
                    timerCancellable?.cancel()
                }
            }
    }
    private func restartTimer() {
        timerCancellable?.cancel()
        startTimer()
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int = UInt64()
        Scanner(string: hex).scanHexInt64(&int)
        let r, g, b: UInt64
        switch hex.count {
        case 6: // RGB (24-bit)
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (1, 1, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: 1
        )
    }
}
