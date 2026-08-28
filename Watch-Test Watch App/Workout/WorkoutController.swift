//
//  WorkoutController.swift
//  Watch-Test Watch App
//
//  Created by Débora Cristina Silva Ferreira on 17/08/26.
//

import Foundation
import WorkoutKit
import HealthKit
import SwiftUI

@Observable
class WorkoutController: NSObject {
    private let healthStore = HKHealthStore()
    
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    
    var heartRate: Double = 0
    var calories: Double = 0
    var distance: Double = 0
    
    private var totalCalories: Double = 0
    private var totalDistance: Double = 0
    
    
    private var typesToRead: Set<HKObjectType> {
        var types = Set<HKObjectType>()
        
        types.insert(HKObjectType.workoutType())
        
        if let heartRate = HKObjectType.quantityType(forIdentifier: .heartRate) {
            types.insert(heartRate)
        }
        
        if let calories = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) {
            types.insert(calories)
        }
        
        if let distance = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning) {
            types.insert(distance)
        }
        
        return types
    }
    
    func requestAuthorization() async throws {
        let workoutType = HKWorkoutType.workoutType()
        
        let typesToShare: Set<HKSampleType> = [
            workoutType
        ]
        
        try await healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead)
    }
    
    func startRunningWorkout() async throws{
        totalCalories = 0
        
        totalDistance = 0
        
        calories = 0
        
        distance = 0
        
        let configuration = HKWorkoutConfiguration()
        
        configuration.activityType = .running
        configuration.locationType = .outdoor
        
        let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
        
        let builder = session.associatedWorkoutBuilder()
        
        let dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: configuration)
        
        builder.dataSource = dataSource
        session.delegate = self
        builder.delegate = self
        
        self.session = session
        self.builder = builder
        
        let startDate = Date()
        
        session.startActivity(with: startDate)
        
        try await builder.beginCollection(at: startDate)
    }
    
    func endRunningWorkout() async throws {
        guard let session,
              let builder else {
            return
        }
        
        session.end()
        
        try await builder.endCollection(at: Date())
        
        var savedCalories = 0.0
        
        if let activeEnergyType = HKQuantityType.quantityType(
            forIdentifier: .activeEnergyBurned
        ),
           let statistics = builder.statistics(for: activeEnergyType),
           let quantity = statistics.sumQuantity() {
            
            savedCalories = quantity.doubleValue(
                for: .kilocalorie()
            )
        }
        
        let workout = try await builder.finishWorkout()
        
        print("Workout salvo com sucesso!")
        print("Duração: \(workout?.duration ?? 0) segundos")
        print("Calorias: \(savedCalories)")
        print("Distância: \(workout?.totalDistance?.doubleValue(for: .meter()) ?? 0)")
        
        self.session = nil
        self.builder = nil
    }
    
    func fetchWorkouts() async throws -> [HKWorkout] {
        let workoutType = HKObjectType.workoutType()
        
        let predicate = HKQuery.predicateForWorkouts(with: .running)
        
        let descriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: workoutType, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: [descriptor] ) { _, sample, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                
                let workouts = (sample as? [HKWorkout]) ?? []
                continuation.resume(returning: workouts)
            }
            
            healthStore.execute(query)
        }
    }
}

extension WorkoutController: HKWorkoutSessionDelegate {
    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        print("Estado mudou:")
        print("\(fromState) → \(toState)")
        print("Data: \(date)")
    }
    
    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: any Error) {
        print("Erro no workout:")
        print(error.localizedDescription)
    }
    
   
    
}

extension WorkoutController: HKLiveWorkoutBuilderDelegate {
    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        for type in collectedTypes {
            
            guard let quantityType = type as? HKQuantityType,
                    let statistics = workoutBuilder.statistics(
                        for: quantityType
                    ),
                  
                    let quantity = statistics.mostRecentQuantity()
                    
            else {
                continue
            }
            
            switch quantityType.identifier {
                
            case HKQuantityTypeIdentifier.heartRate.rawValue:
                heartRate = quantity.doubleValue(
                    for: HKUnit.count().unitDivided(
                        by: HKUnit.minute()
                    )
                )
                
                print("BPM: \(heartRate)")
                
            case HKQuantityTypeIdentifier.activeEnergyBurned.rawValue:
                
                let currentCalories = quantity.doubleValue(
                    for: HKUnit.kilocalorie()
                )
                
                totalCalories += currentCalories
                calories = totalCalories
                
                print("Calorias: \(calories)")
                
            case HKQuantityTypeIdentifier.distanceWalkingRunning.rawValue:
                let currentDistance = quantity.doubleValue(
                    for: HKUnit.meter()
                )
                
                if currentDistance > totalDistance {
                    totalDistance = currentDistance
                }
                
                distance = totalDistance
                
                print("Distância: \(distance)m")
                
            default:
                break
                
            }
            
        }
    }
    
    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {
        print("Evento recebido")
    }
    
    
}
