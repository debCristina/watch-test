//
//  ContentView.swift
//  Watch-Test Watch App
//
//  Created by Débora Cristina Silva Ferreira on 12/08/26.
//

import SwiftUI
import WatchKit
import HealthKit

struct HealthView: View {
    
    let healthStore = HKHealthStore()
    @State private var calories: Double = 0
    @State private var bloodType: String = "Carregando..."
    
    let allTypes: Set<HKObjectType> = [
        HKQuantityType.workoutType(),
        HKQuantityType(.activeEnergyBurned),
        HKQuantityType(.distanceCycling),
        HKQuantityType(.distanceWalkingRunning),
        HKQuantityType(.distanceWheelchair),
        HKQuantityType(.heartRate)
    ]
    
    @State private var heartRate: Double?
    @State private var isLoading = false
    
    var body: some View {
        VStack(spacing: 12) {
            
          Text("Tipo sanguíneo: \(bloodType)")
               
            Text("Calorias: \(calories, specifier: "%.0f") kcal")
            
        }
        .task {
            do {
                await requestHealthKitAuthorization()
                
                bloodType = try getBloodType()
                calories = try await getTodayCalories()
                
            } catch {
                bloodType = "Não informado"
                print(error.localizedDescription)
            }
        }
        .padding()
    }
    
    private func requestHealthKitAuthorization() async {
        
        guard HKHealthStore.isHealthDataAvailable() else {
            print("HealthKit não está disponível")
            return
        }
        
        do {
            try await healthStore.requestAuthorization(
                toShare: [],
                read: allTypes
            )
            
            print("Permissão solicitada!")
            
            await MainActor.run {
                WKInterfaceDevice.current().play(.success)
            }
        } catch {
            print("Erro: \(error.localizedDescription)")
        }
    }
    
    func getBloodType() throws -> String {
        let bloodType = try healthStore.bloodType()
        return bloodType.bloodType.nome
    }
    
    private func getTodayCalories() async throws -> Double {
        // define o tipo de dado que quero buscar (calorias)
        let type = HKQuantityType(.activeEnergyBurned)
        
        // crio um calendario
        let calendar = Calendar.current
        // data de inicio para a busca é o inicio do dia de hoje
        let startOfDay = calendar.startOfDay(for: Date())
        // ate o momento
        let endOfDay = Date()
        
        // o predicado usa o inicio do dia ate o final
        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: endOfDay,
            options: .strictStartDate
        )
        
        return try await withCheckedThrowingContinuation { continuation in
            
            // cria a busca
            let query = HKStatisticsQuery(
                // com o tipo de dado buscado
                quantityType: type,
                // no tempo definido
                quantitySamplePredicate: predicate,
                // com a opcao de somar todos os registros
                options: .cumulativeSum
            ) { _, statistics, error in
                
                // verifica se deu algum erro e retorna
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                
                // pega o resultado obtido e tranforma em double
                let calories = statistics?
                    .sumQuantity()?
                    .doubleValue(for: .kilocalorie()) ?? 0
                
                continuation.resume(returning: calories)
            }
            // executa a query
            healthStore.execute(query)
        }
    }
}

extension HKBloodType {
    var nome: String {
        switch self {
        case .aPositive:
            return "A+"
        case .aNegative:
            return "A-"
        case .bPositive:
            return "B+"
        case .bNegative:
            return "B-"
        case .abPositive:
            return "AB+"
        case .abNegative:
            return "AB-"
        case .oPositive:
            return "O+"
        case .oNegative:
            return "O-"
        case .notSet:
            return "Não informado"
        @unknown default:
            return "Não informado"
        }
    }
}


#Preview {
    HealthView()
}
