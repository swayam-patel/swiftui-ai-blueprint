//
//  ContentView.swift
//  AISwiftIntegration
//
//  Created by Swayam Patel on 16/08/26.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            NavigationStack {
                ImageClassifierView()
            }
            .tabItem {
                Label("On-Device", systemImage: "iphone.gen3")
            }
            
            NavigationStack {
                ChatView()
            }
            .tabItem {
                Label("Cloud API", systemImage: "cloud")
            }
        }
    }
}

#Preview {
    ContentView()
}
