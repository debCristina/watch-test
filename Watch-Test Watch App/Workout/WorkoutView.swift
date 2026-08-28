//
//  WorkoutView.swift
//  Watch-Test Watch App
//
//  Created by Débora Cristina Silva Ferreira on 17/08/26.
//

import Foundation
import WorkoutKit
import HealthKit
import SwiftUI

struct WorkoutView: View {
    @State private var workoutController = WorkoutController()
    @State private var isRunning = false
    @State private var errorMessage: String?
    
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text("Corrida")
                    .font(.headline)
                
                Text("\(workoutController.heartRate, specifier: "%.0f") BPM")
                
                Text("\(workoutController.calories, specifier: "%.0f") kcal")
                
                Text("\(workoutController.distance, specifier: "%.0f") m")
                
                Button(isRunning ? "Finalizar" : "Começar") {
                    Task {
                        do {
                            if isRunning {
                                try await workoutController.endRunningWorkout()
                                isRunning = false
                            } else {
                                try await workoutController.requestAuthorization()
                                try await workoutController.startRunningWorkout()
                                isRunning = true
                            }
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                }
                
                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption2)
                        .foregroundStyle(.red)
                }
            }
            .padding()
        }
    }
}

#Preview {
    
    WorkoutView()
    
}
