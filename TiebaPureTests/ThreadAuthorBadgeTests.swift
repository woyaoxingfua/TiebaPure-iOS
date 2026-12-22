import XCTest
import UIKit
@testable import TiebaPure

final class ThreadAuthorBadgeTests: XCTestCase {
    func testSubpostInlinePrefixKeepsThreadAuthorBadgeSeparateFromUsernameText() {
        let author = UserSummary(
            id: 8,
            name: "subpost_user",
            displayName: "楼中楼用户",
            portrait: ""
        )
        let parts = SubpostInlinePrefix.parts(author: author, isThreadAuthor: true)

        XCTAssertEqual(parts, [
            .user(author),
            .text(" "),
            .threadAuthorBadge,
            .text(": ")
        ])
        XCTAssertFalse(parts.compactMap(\.plainText).joined().contains("楼主"))
    }

    func testSubpostInlinePrefixOmitsThreadAuthorBadgeForOtherUsers() {
        let author = UserSummary(
            id: 9,
            name: "ordinary_user",
            displayName: "普通用户",
            portrait: ""
        )
        let parts = SubpostInlinePrefix.parts(author: author, isThreadAuthor: false)

        XCTAssertEqual(parts, [.user(author), .text(": ")])
    }

    func testSubpostInlineAuthorUsesTheSameSecondaryNativeLinkAsReplyTarget() throws {
        let author = UserSummary(
            id: 9,
            name: "ordinary_user",
            displayName: "回复作者",
            portrait: "tb.1.reply_author"
        )
        let text = InlineContentText(
            blocks: [.text("回复 "), .mention(userID: 42, text: "被回复用户")],
            style: .subpost,
            prefixParts: [.user(author), .text(": ")],
            onOpenUser: { _ in }
        ).attributedString()

        let authorRange = (text.string as NSString).range(of: "回复作者")
        let targetRange = (text.string as NSString).range(of: "被回复用户")
        let authorColor = try XCTUnwrap(
            text.attribute(.foregroundColor, at: authorRange.location, effectiveRange: nil) as? UIColor
        )
        let targetColor = try XCTUnwrap(
            text.attribute(.foregroundColor, at: targetRange.location, effectiveRange: nil) as? UIColor
        )
        let authorURL = try XCTUnwrap(
            text.attribute(.link, at: authorRange.location, effectiveRange: nil) as? URL
        )
        let targetURL = try XCTUnwrap(
            text.attribute(.link, at: targetRange.location, effectiveRange: nil) as? URL
        )

        XCTAssertEqual(authorColor, InlineUserNamePresentation.foregroundColor)
        XCTAssertEqual(targetColor, InlineUserNamePresentation.foregroundColor)
        let decodedAuthor = try XCTUnwrap(InlineUserProfileLink.user(from: authorURL))
        XCTAssertEqual(decodedAuthor.id, author.id)
        XCTAssertEqual(decodedAuthor.displayNameResolved, author.displayNameResolved)
        XCTAssertEqual(decodedAuthor.portrait, author.portrait)
        XCTAssertEqual(InlineUserProfileLink.user(from: targetURL)?.id, 42)
    }
}

final class TallImageLayoutTests: XCTestCase {
    func testTallImageHeightIsCappedByWidthAndAbsoluteLimit() {
        let image = ImageContent(thumbnailURL: nil, originalURL: nil, width: 100, height: 1_000, showOriginalButton: true)

        XCTAssertEqual(InlineImageLayoutPolicy.height(containerWidth: 320, image: image), 480)
        XCTAssertEqual(InlineImageLayoutPolicy.height(containerWidth: 1_000, image: image), 600)
        XCTAssertTrue(InlineImageLayoutPolicy.isTall(image))
    }
}


final class SubpostPreviewImageTests: XCTestCase {
    func testInlineContentTextRendersImagePlaceholderOnlyWhenEnabled() {
        let image = ImageContent(
            thumbnailURL: URL(string: "https://image.example/thumb.jpg"),
            originalURL: URL(string: "https://image.example/origin.jpg"),
            width: 800,
            height: 600,
            showOriginalButton: false
        )
        let author = UserSummary(id: 9, name: "u", displayName: "发图用户", portrait: "")

        let defaultText = InlineContentText(
            blocks: [.image(image)],
            style: .subpost,
            prefixParts: [.user(author), .text(": ")]
        )
        XCTAssertFalse(defaultText.attributedString().string.contains("[图片]"))
        XCTAssertFalse(defaultText.accessibilityText().contains("[图片]"))

        let imageOnly = InlineContentText(
            blocks: [.image(image)],
            style: .subpost,
            prefixParts: [.user(author), .text(": ")],
            showsInlineImagePlaceholder: true
        )
        XCTAssertEqual(imageOnly.attributedString().string, "发图用户: [图片]")
        XCTAssertEqual(imageOnly.accessibilityText(), "发图用户: [图片]")

        let mixed = InlineContentText(
            blocks: [.text("看这张 "), .image(image)],
            style: .subpost,
            prefixParts: [.user(author), .text(": ")],
            showsInlineImagePlaceholder: true
        )
        XCTAssertEqual(mixed.attributedString().string, "发图用户: 看这张 [图片]")
        XCTAssertEqual(mixed.accessibilityText(), "发图用户: 看这张 [图片]")

        let noTrailingSpace = InlineContentText(
            blocks: [.text("看这张"), .image(image)],
            style: .subpost,
            prefixParts: [.user(author), .text(": ")],
            showsInlineImagePlaceholder: true
        )
        XCTAssertEqual(noTrailingSpace.attributedString().string, "发图用户: 看这张 [图片]")
        XCTAssertEqual(noTrailingSpace.accessibilityText(), "发图用户: 看这张 [图片]")

        let multipleImages = InlineContentText(
            blocks: [.text("看这些"), .image(image), .image(image)],
            style: .subpost,
            prefixParts: [.user(author), .text(": ")],
            showsInlineImagePlaceholder: true
        )
        XCTAssertEqual(multipleImages.attributedString().string, "发图用户: 看这些 [图片×2]")
        XCTAssertEqual(multipleImages.accessibilityText(), "发图用户: 看这些 [图片×2]")
    }

    func testSubpostImageLayoutPolicyFitsWithinBounds() {
        let cases: [CGFloat] = [16.0 / 9.0, 9.0 / 16.0, 100.0 / 1000.0, 1.0, 0.0, .nan]
        for ratio in cases {
            let size = SubpostImageLayoutPolicy.fittedSize(
                aspectRatio: ratio,
                maxWidth: 200,
                maxHeight: 220
            )
            XCTAssertGreaterThanOrEqual(size.width, SubpostImageLayoutPolicy.minimumSideLength)
            XCTAssertLessThanOrEqual(size.width, 200)
            XCTAssertGreaterThanOrEqual(size.height, SubpostImageLayoutPolicy.minimumSideLength)
            XCTAssertLessThanOrEqual(size.height, 220)
        }

        let wide = SubpostImageLayoutPolicy.fittedSize(aspectRatio: 2.0, maxWidth: 200, maxHeight: 220)
        XCTAssertEqual(wide.width, 200, accuracy: 0.01)
        XCTAssertEqual(wide.height, 100, accuracy: 0.01)

        let tall = SubpostImageLayoutPolicy.fittedSize(aspectRatio: 0.5, maxWidth: 200, maxHeight: 220)
        XCTAssertEqual(tall.width, 110, accuracy: 0.01)
        XCTAssertEqual(tall.height, 220, accuracy: 0.01)
    }

    func testSubpostPreviewImagePolicyExtractsAndCapsThumbnails() {
        let images = (1...5).map { index in
            ImageContent(
                thumbnailURL: URL(string: "https://image.example/thumb-\(index).jpg"),
                originalURL: URL(string: "https://image.example/origin-\(index).jpg"),
                width: 400,
                height: 300,
                showOriginalButton: false
            )
        }
        let blocks: [ContentBlock] = [.text("多图")] + images.map(ContentBlock.image)
        XCTAssertEqual(SubpostPreviewImagePolicy.allImages(in: blocks).count, 5)
        XCTAssertEqual(SubpostPreviewImagePolicy.previewImages(in: blocks).count, 3)
        XCTAssertEqual(
            SubpostPreviewImagePolicy.previewImages(in: blocks).map(\.thumbnailURL),
            images.prefix(3).map(\.thumbnailURL)
        )
    }

    func testPostMapperSubpostMapsImageContentBlock() {
        var text = Tieba_PbContent()
        text.type = 0
        text.text = "看看图"

        var image = Tieba_PbContent()
        image.type = 3
        image.cdnSrc = "https://image.example/sub-thumb.jpg"
        image.originSrc = "https://image.example/sub-origin.jpg"
        image.bsize = "640,480"
        image.showOriginalBtn = 1

        var subpost = Tieba_SubPostList()
        subpost.id = 777
        subpost.authorID = 8
        subpost.content = [text, image]

        let mapped = PostMapper.subpost(subpost, usersByID: [:])
        XCTAssertEqual(mapped.blocks.count, 2)
        guard case let .image(content) = mapped.blocks[1] else {
            return XCTFail("Expected mapped image block")
        }
        XCTAssertEqual(content.thumbnailURL?.absoluteString, "https://image.example/sub-thumb.jpg")
        XCTAssertEqual(content.originalURL?.absoluteString, "https://image.example/sub-origin.jpg")
        XCTAssertEqual(content.width, 640)
        XCTAssertEqual(content.height, 480)
        XCTAssertTrue(content.showOriginalButton)
    }
}
