//
//  StoreDemoPromo.swift
//  VILLE
//
//  The reviews of a promo video (store/promo/README.md), given by the
//  `PromoReels` UI test when it launches VILLE with
//  `-StoreScreenshots 8-promo`. They're real, public reviews, so they never
//  go in the app or the repo: `store/promo/reviews.py` reads them from each
//  author's RSS and `record-device-test.sh` hands them over as JSON. Debug builds only,
//  like the rest of `StoreDemo`.
//

#if DEBUG
import Foundation
import SwiftData

/// One review as published, with the fields `RSSService` reads.
private struct PromoReview: Decodable {
    let id: String
    let username: String
    let authorName: String
    let link: String
    let publishedAt: Date
    let watchedOn: Date?
    let filmTitle: String
    let filmYear: Int?
    let tmdbID: Int?
    let rating: Double?
    let liked: Bool
    let isRewatch: Bool
    let containsSpoilers: Bool
    let reviewHTML: String
    /// Already in Bookmarks when the video starts. Missing in older lists.
    let isSaved: Bool?

    var parsed: ParsedReview {
        ParsedReview(
            id: id,
            username: username,
            authorName: authorName,
            link: link,
            publishedAt: publishedAt,
            watchedOn: watchedOn,
            filmTitle: filmTitle,
            filmYear: filmYear,
            tmdbID: tmdbID,
            rating: rating,
            liked: liked,
            isRewatch: isRewatch,
            containsSpoilers: containsSpoilers,
            reviewHTML: reviewHTML,
            wordCount: ReviewLength.words(in: ReviewHTML.plainText(from: reviewHTML))
        )
    }
}

enum StoreDemoPromo {
    private static let environment = ProcessInfo.processInfo.environment

    /// Posters off with PROMO_POSTERS=0: each video is recorded both ways.
    static var showsPosters: Bool { environment["PROMO_POSTERS"] != "0" }

    /// Backdrops off with PROMO_BACKDROPS=0, as VILLE comes by default.
    static var showsBackdrops: Bool { environment["PROMO_BACKDROPS"] != "0" }

    /// Dark unless PROMO_APPEARANCE=light.
    static var appearance: Appearance { environment["PROMO_APPEARANCE"] == "light" ? .light : .dark }

    /// In the order of the video. Stops at once if they're missing: a video
    /// of an empty feed is no use.
    private static let reviews: [PromoReview] = {
        guard let json = environment["PROMO_REVIEWS"] else {
            fatalError("StoreDemoPromo: PROMO_REVIEWS is missing, run it with store/promo/record-device-test.sh")
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            return try decoder.decode([PromoReview].self, from: Data(json.utf8))
        } catch {
            fatalError("StoreDemoPromo: could not read PROMO_REVIEWS — \(error)")
        }
    }()

    /// Saves the reviews and their authors. Art isn't settled: it comes
    /// from TMDB, as on any reader's iPhone.
    static func insert(into context: ModelContext) {
        for (index, review) in reviews.enumerated() {
            let saved = Review(from: review.parsed)
            // An hour apart, in the list's order: the ones the video
            // bookmarks go on top.
            if review.isSaved == true {
                saved.bookmarkedAt = Date.now.addingTimeInterval(-3600 * Double(index + 1))
            }
            context.insert(saved)
        }
        let names = Dictionary(reviews.map { ($0.username, $0.authorName) }, uniquingKeysWith: { first, _ in first })
        for (username, name) in names {
            context.insert(FollowedUser(username: username, displayName: name))
        }
    }

    static func arrange(_ candidates: [ReelCandidate], count: Int) -> [ReelCandidate] {
        let ids = reviews.map(\.id)
        let rank = { (candidate: ReelCandidate) in ids.firstIndex(of: candidate.id) ?? ids.count }
        return Array(candidates.sorted { rank($0) < rank($1) }.prefix(count))
    }
}
#endif
