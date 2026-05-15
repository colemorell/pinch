//
//  CalibrateView.swift
//  pinch
//
//  Created by Cole Morell on 10/8/25.
//

import SwiftUI

struct CalibrateView: View {
    @ObservedObject var gestureHandler: GestureHandler
    @State private var step: Int = 0
    @State private var viewingHeight: Double = 0
    @State private var viewingHeightSamples: [Double] = []
    @State private var isAveragingViewingHeight = false
    @Environment(\.presentationMode) var presentationMode

    var body: some View {
        NavigationView {
            VStack {
                Spacer()
                Group {
                    switch step {
                    case 0:
                        VStack(spacing: 6) {
                            Spacer()
                            Image("pinch-white-horizontal")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 100, height: 100)
                            Spacer().frame(height: 16)
                            VStack {
                                CalButton(title: "Get Started", action: {
                                    WKInterfaceDevice.current().play(.directionUp)
                                    step = 1
                                })
                            }
                            .padding(.top, 8)
                        }
                    case 1:
                        VStack(spacing: 16) {
                            Text("Set your arms to your sides")
                                .font(.title3)
                                .bold()
                                .multilineTextAlignment(.center)
                            VStack {
                                CalButton(title: "Start", action: {
                                    WKInterfaceDevice.current().play(.directionUp)
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                                        if let gravityZ = gestureHandler.motionManager.deviceMotion?.gravity.z {
                                            gestureHandler.wristDownGravityZ = gravityZ
                                            print("Captured wristDownGravityZ: \(gravityZ)")
                                            UserDefaults.standard.set(gravityZ, forKey: "wristDownGravityZ")
                                            UserDefaults.standard.synchronize()
                                        }
                                        WKInterfaceDevice.current().play(.success)
                                        step = 2
                                    }
                                })
                            }
                            .padding(.top, 8)
                        }
                    case 2:
                        VStack(spacing: 16) {
                            Text("Great, now keep your wrist at normal viewing height")
                                .font(.title3)
                                .bold()
                                .multilineTextAlignment(.center)
                            VStack {
                                CalButton(title: "Start", action: {
                                    WKInterfaceDevice.current().play(.directionUp)
                                    viewingHeightSamples = []
                                    isAveragingViewingHeight = true
                                    let start = Date()
                                    Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { timer in
                                        if let pitch = gestureHandler.motionManager.deviceMotion?.attitude.pitch {
                                            viewingHeightSamples.append(pitch)
                                        }
                                        if Date().timeIntervalSince(start) > 1.5 {
                                            timer.invalidate()
                                            isAveragingViewingHeight = false
                                            if !viewingHeightSamples.isEmpty {
                                                viewingHeight = viewingHeightSamples.reduce(0, +) / Double(viewingHeightSamples.count)
                                            }
                                            if let gravityZ = gestureHandler.motionManager.deviceMotion?.gravity.z {
                                                gestureHandler.viewingGravityZ = gravityZ
                                                print("Captured viewingGravityZ: \(gravityZ)")
                                                UserDefaults.standard.set(gravityZ, forKey: "viewingGravityZ")
                                                UserDefaults.standard.synchronize()
                                                WKInterfaceDevice.current().play(.success)
                                            }
                                            step = 3
                                        }
                                    }
                                })
                            }
                            .padding(.top, 8)
                        }
                    case 3:
                        VStack(spacing: 12) {
                            Text("Turn your wrist all the way left")
                                .font(.title3)
                                .bold()
                                .multilineTextAlignment(.center)
                            Text("Act like you’re turning a volume knob")
                                .font(.footnote)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.bottom, 6)
                            VStack {
                                CalButton(title: "Start", action: {
                                    WKInterfaceDevice.current().play(.directionUp)
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                        gestureHandler.setPointA()
                                        step = 4
                                    }
                                })
                            }
                            .padding(.top, 8)
                        }
                    case 4:
                        VStack(spacing: 12) {
                            Text("Turn your wrist all the way right")
                                .font(.title3)
                                .bold()
                                .multilineTextAlignment(.center)
                            Text("Most users leave wrist flat.")
                                .font(.footnote)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.bottom, 6)
                            VStack {
                                CalButton(title: "Start", action: {
                                    WKInterfaceDevice.current().play(.directionUp)
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                        gestureHandler.setPointB()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                            step = 5
                                        }
                                    }
                                })
                            }
                            .padding(.top, 8)
                        }
                    case 5:
                        VStack(spacing: 18) {
                            Text("Setup complete")
                                .font(.title3)
                                .bold()
                            VStack {
                                CalButton(title: "Start listening", action: {
                                    WKInterfaceDevice.current().play(.success)
                                    presentationMode.wrappedValue.dismiss()
                                })
                            }
                            .padding(.top, 20)
                        }
                    default:
                        EmptyView()
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .background(Color.black.opacity(0.01))
            .edgesIgnoringSafeArea(.all)
            .navigationBarBackButtonHidden(true)
        }
    }
}

struct CalButton: View {
    var title: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .fontWeight(.bold)
                .foregroundColor(.black)
                .frame(maxWidth: .infinity, minHeight: 38)
                .padding(.horizontal, 8)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.06), radius: 1, x: 0, y: 1)
                )
        }
        .buttonStyle(PlainButtonStyle())
        .padding(.horizontal, 2)
    }
}

#Preview {
    CalibrateView(gestureHandler: GestureHandler())
}
