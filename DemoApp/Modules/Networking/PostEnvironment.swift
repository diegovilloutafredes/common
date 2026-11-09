//
//  PostEnvironment.swift
//  DemoApp
//

import Foundation
import Common

// MARK: - PostEnvironment
enum PostEnvironment: Environment {
    case posts

    static var current: PostEnvironment { .posts }
    static var baseURLAsString: String { "https://jsonplaceholder.typicode.com" }
}
