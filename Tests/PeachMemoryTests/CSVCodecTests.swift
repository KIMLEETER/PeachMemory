#if canImport(Testing)
import Testing
@testable import PeachMemory

@Test
func csvRoundTripKeepsCommasQuotesAndLineBreaks() {
    let rows = [
        ["set_title", "prompt", "accepted_answers"],
        ["라틴어", "Simon, amās mē?", "시몬아, \"사랑하느냐?\""],
        ["구문", "line one\nline two", "두 줄"]
    ]

    let encoded = CSVCodec.encode(rows)
    let decoded = CSVCodec.decode(encoded)

    #expect(decoded == rows)
}
#endif
