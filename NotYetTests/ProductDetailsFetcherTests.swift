import XCTest
@testable import NotYet

final class ProductDetailsFetcherTests: XCTestCase {
    private let parser = ProductDetailsParser()

    func testParsesSchemaProductNamePriceAndCurrency() {
        let html = #"""
        <html>
          <head>
            <script type="application/ld+json">
              {
                "@context": "https://schema.org",
                "@type": "Product",
                "name": "Linen &amp; wool shirt",
                "offers": {
                  "@type": "Offer",
                  "price": "49.95",
                  "priceCurrency": "GBP"
                }
              }
            </script>
          </head>
        </html>
        """#

        let details = parser.parse(html: html)

        XCTAssertEqual(details.title, "Linen & wool shirt")
        XCTAssertEqual(details.priceMinorUnits, 4_995)
        XCTAssertEqual(details.currencyCode, "GBP")
    }

    func testParsesProductInsideJSONLDGraphAndAggregateOffer() {
        let html = #"""
        <script type="application/ld+json">
          {
            "@graph": [
              { "@type": "Organization", "name": "Shop" },
              {
                "@type": ["Thing", "Product"],
                "name": "Desk lamp",
                "offers": {
                  "@type": "AggregateOffer",
                  "lowPrice": 24.5,
                  "priceCurrency": "EUR"
                }
              }
            ]
          }
        </script>
        """#

        let details = parser.parse(html: html)

        XCTAssertEqual(details.title, "Desk lamp")
        XCTAssertEqual(details.priceMinorUnits, 2_450)
        XCTAssertEqual(details.currencyCode, "EUR")
    }

    func testFallsBackToOpenGraphMetadataWithEuropeanPrice() {
        let html = #"""
        <meta content='Noise-cancelling &amp; headphones' property='og:title'>
        <meta content='1.299,95' property='product:price:amount'>
        <meta content='EUR' property='product:price:currency'>
        """#

        let details = parser.parse(html: html)

        XCTAssertEqual(details.title, "Noise-cancelling & headphones")
        XCTAssertEqual(details.priceMinorUnits, 129_995)
        XCTAssertEqual(details.currencyCode, "EUR")
    }

    func testFallsBackToTitleAndItemProperties() {
        let html = #"""
        <html>
          <head><title>Everyday trainers</title></head>
          <body>
            <span itemprop="price" content="79.90">€79.90</span>
            <meta itemprop="priceCurrency" content="EUR">
          </body>
        </html>
        """#

        let details = parser.parse(html: html)

        XCTAssertEqual(details.title, "Everyday trainers")
        XCTAssertEqual(details.priceMinorUnits, 7_990)
        XCTAssertEqual(details.currencyCode, "EUR")
    }

    func testReturnsEmptyDetailsWhenPageHasNoProductMetadata() {
        let details = parser.parse(html: "<html><body>Nothing useful here</body></html>")

        XCTAssertTrue(details.isEmpty)
        XCTAssertNil(details.currencyCode)
    }

    func testNormalizesProductURLs() {
        XCTAssertEqual(
            ProductDetailsFetcher.normalizedURL(from: " shop.example.com/products/lamp ")?.absoluteString,
            "https://shop.example.com/products/lamp"
        )
        XCTAssertEqual(
            ProductDetailsFetcher.normalizedURL(from: "http://shop.example.com/lamp")?.absoluteString,
            "http://shop.example.com/lamp"
        )
        XCTAssertNil(ProductDetailsFetcher.normalizedURL(from: "not a url"))
        XCTAssertNil(ProductDetailsFetcher.normalizedURL(from: "ftp://shop.example.com/lamp"))
    }
}
