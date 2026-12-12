import Foundation
import Testing
import DaxLibavformat
import DaxLibavcodec
import DaxLibavutil
@testable import DaxEngine

@Suite("ST 2094-40 dynamic metadata priority option", .serialized, .timeLimit(.minutes(3)))
@MainActor
struct HDR10PlusPriorityOptionTests {

    @Test("Resolves to baseLayerOnly only when ST 2094-40 is present and kept")
    func resolution() {
        let option = DolbyVisionHandling.baseLayerOnlyWhenHDR10Plus
        for profile in [nil, 5, 7, 8, 10] as [Int?] {
            #expect(option.resolved(forDolbyVisionProfile: profile, carriesHDR10Plus: true, hdr10PlusHandling: .keep) == .baseLayerOnly)
            #expect(option.resolved(forDolbyVisionProfile: profile, carriesHDR10Plus: false, hdr10PlusHandling: .keep) == .automatic)
            #expect(option.resolved(forDolbyVisionProfile: profile, carriesHDR10Plus: true, hdr10PlusHandling: .strip) == .automatic)
            #expect(option.resolved(forDolbyVisionProfile: profile) == .automatic)
        }
    }

    @Test("Head peek gate runs only for dual-metadata PQ streams")
    func scansHeadGate() {
        #expect(ForcedDolbyVisionHDR10Plus.scansHeadForHDR10PlusPriority(
            dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus, hdr10PlusHandling: .keep,
            detectedFormat: .dolbyVision, baseLayerPresentable: true,
            dvBLCompatID: 1, baseTransfer: AVCOL_TRC_SMPTE2084, isLive: false))
        #expect(ForcedDolbyVisionHDR10Plus.scansHeadForHDR10PlusPriority(
            dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus, hdr10PlusHandling: .keep,
            detectedFormat: .dolbyVision, baseLayerPresentable: true,
            dvBLCompatID: 6, baseTransfer: AVCOL_TRC_SMPTE2084, isLive: false))
        #expect(!ForcedDolbyVisionHDR10Plus.scansHeadForHDR10PlusPriority(
            dolbyVisionHandling: .automatic, hdr10PlusHandling: .keep,
            detectedFormat: .dolbyVision, baseLayerPresentable: true,
            dvBLCompatID: 1, baseTransfer: AVCOL_TRC_SMPTE2084, isLive: false))
        #expect(!ForcedDolbyVisionHDR10Plus.scansHeadForHDR10PlusPriority(
            dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus, hdr10PlusHandling: .strip,
            detectedFormat: .dolbyVision, baseLayerPresentable: true,
            dvBLCompatID: 1, baseTransfer: AVCOL_TRC_SMPTE2084, isLive: false))
        #expect(!ForcedDolbyVisionHDR10Plus.scansHeadForHDR10PlusPriority(
            dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus, hdr10PlusHandling: .keep,
            detectedFormat: .hdr10, baseLayerPresentable: true,
            dvBLCompatID: 1, baseTransfer: AVCOL_TRC_SMPTE2084, isLive: false))
        #expect(!ForcedDolbyVisionHDR10Plus.scansHeadForHDR10PlusPriority(
            dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus, hdr10PlusHandling: .keep,
            detectedFormat: .dolbyVision, baseLayerPresentable: false,
            dvBLCompatID: 0, baseTransfer: AVCOL_TRC_UNSPECIFIED, isLive: false))
        #expect(!ForcedDolbyVisionHDR10Plus.scansHeadForHDR10PlusPriority(
            dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus, hdr10PlusHandling: .keep,
            detectedFormat: .dolbyVision, baseLayerPresentable: true,
            dvBLCompatID: 4, baseTransfer: AVCOL_TRC_ARIB_STD_B67, isLive: false))
        #expect(!ForcedDolbyVisionHDR10Plus.scansHeadForHDR10PlusPriority(
            dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus, hdr10PlusHandling: .keep,
            detectedFormat: .dolbyVision, baseLayerPresentable: true,
            dvBLCompatID: 2, baseTransfer: AVCOL_TRC_BT709, isLive: false))
        #expect(!ForcedDolbyVisionHDR10Plus.scansHeadForHDR10PlusPriority(
            dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus, hdr10PlusHandling: .keep,
            detectedFormat: .dolbyVision, baseLayerPresentable: true,
            dvBLCompatID: 1, baseTransfer: AVCOL_TRC_SMPTE2084, isLive: true))
    }

    /// Builds an MP4 with a DV config record over either the ST 2094-40 fixture or the same
    /// bitstream with ST 2094-40 SEI stripped (single-format ST 2094-10 test fixture).
    private func makeFixture(profile: UInt8, compat: UInt8, includeHDR10Plus: Bool) throws -> Data {
        if includeHDR10Plus {
            return try SupersededProbeGeometryTests.dolbyVisionRecordOverHDR10(profile: profile, blCompatID: compat)
        }
        let video = Demuxer()
        defer { video.close() }
        try video.open(reader: DataIOReader(data: ProbeTestFixtures.hdr10Plus()), formatHint: "mp4")
        let source = try #require(video.stream(at: video.videoStreamIndex))
        let parameters = source.pointee.codecpar.pointee
        let framing: VideoNALFraming = NALUnitChain.lengthPrefixSize(
            codecID: parameters.codec_id,
            extradata: parameters.extradata,
            extradataSize: Int(parameters.extradata_size)
        ).map { .lengthPrefixed(size: $0) } ?? .annexB

        var output: UnsafeMutablePointer<AVFormatContext>?
        try #require(avformat_alloc_output_context2(&output, nil, "mp4", nil) >= 0)
        let context = try #require(output)
        defer { avformat_free_context(context) }
        context.pointee.strict_std_compliance = FF_COMPLIANCE_UNOFFICIAL

        var io: UnsafeMutablePointer<AVIOContext>?
        try #require(avio_open_dyn_buf(&io) >= 0)
        let buffer = try #require(io)
        context.pointee.pb = buffer
        var bytes: UnsafeMutablePointer<UInt8>?
        var bufferClosed = false
        defer {
            if !bufferClosed { _ = avio_close_dyn_buf(buffer, &bytes) }
            av_free(bytes)
        }

        let target = try #require(avformat_new_stream(context, nil))
        let codecpar = try #require(target.pointee.codecpar)
        try #require(avcodec_parameters_copy(codecpar, source.pointee.codecpar) >= 0)
        target.pointee.time_base = source.pointee.time_base
        var recordSize = 0
        let record = try #require(av_dovi_alloc(&recordSize))
        record.pointee.dv_version_major = 1
        record.pointee.dv_profile = profile
        record.pointee.dv_level = 1
        record.pointee.rpu_present_flag = 1
        record.pointee.bl_present_flag = 1
        record.pointee.dv_bl_signal_compatibility_id = compat
        guard av_packet_side_data_add(&codecpar.pointee.coded_side_data, &codecpar.pointee.nb_coded_side_data,
                                      AV_PKT_DATA_DOVI_CONF, UnsafeMutableRawPointer(record), recordSize, 0) != nil else {
            av_free(record)
            throw DemuxerError.openFailed(code: -1)
        }

        try #require(avformat_write_header(context, nil) >= 0)
        while let packet = try video.readPacket() {
            var owned: UnsafeMutablePointer<AVPacket>? = packet
            defer { trackedPacketFree(&owned) }
            guard packet.pointee.stream_index == video.videoStreamIndex else { continue }
            HDR10PlusMetadataScan.stripHDR10Plus(packet, codecID: codecpar.pointee.codec_id, framing: framing)
            av_packet_rescale_ts(packet, source.pointee.time_base, target.pointee.time_base)
            packet.pointee.stream_index = 0
            packet.pointee.pos = -1
            try #require(av_interleaved_write_frame(context, packet) >= 0)
        }
        try #require(av_write_trailer(context) >= 0)
        let count = avio_close_dyn_buf(buffer, &bytes)
        bufferClosed = true
        context.pointee.pb = nil
        try #require(count > 0)
        return Data(bytes: try #require(bytes), count: Int(count))
    }

    @Test("Dual-metadata Profile 8.1 prioritizes ST 2094-40 base layer")
    func dualMetadataProfile81TakesHDR10Plus() async throws {
        let engine = try DaxEngine()
        defer { engine.stop() }
        let data = try makeFixture(profile: 8, compat: 1, includeHDR10Plus: true)
        _ = try await engine.load(
            source: .custom(DataIOReader(data: data), formatHint: "mp4"),
            options: LoadOptions(dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus, autoplay: false))
        #expect(engine.sourceDVProfile == 8)
        #expect(engine.sessionDolbyVisionHandling == .baseLayerOnly)
        #expect(engine.nativeVideoSession?.dolbyVisionHandling == .baseLayerOnly)
        #expect(engine.nativeVideoSession?.masterCarriesSupplementalCodecs == false)
        #expect(engine.sourceCarriesHDR10PlusMetadata == true)
        #expect(engine.videoFormat != .dolbyVision)
    }

    @Test("Dual-metadata Profile 7 skips conversion and takes ST 2094-40 base layer")
    func dualMetadataProfile7TakesHDR10Plus() async throws {
        let engine = try DaxEngine()
        defer { engine.stop() }
        let data = try makeFixture(profile: 7, compat: 6, includeHDR10Plus: true)
        _ = try await engine.load(
            source: .custom(DataIOReader(data: data), formatHint: "mp4"),
            options: LoadOptions(dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus, autoplay: false))
        #expect(engine.sourceDVProfile == 7)
        #expect(engine.sessionDolbyVisionHandling == .baseLayerOnly)
        #expect(engine.nativeVideoSession?.dolbyVisionHandling == .baseLayerOnly)
        #expect(engine.dolbyVisionConversion == nil)
        #expect(engine.nativeVideoSession?.masterCarriesSupplementalCodecs == false)
    }

    @Test("Single-format Profile 8.1 without ST 2094-40 keeps automatic ST 2094-10 route")
    func singleFormatProfile81KeepsAutomatic() async throws {
        let engine = try DaxEngine()
        defer { engine.stop() }
        let data = try makeFixture(profile: 8, compat: 1, includeHDR10Plus: false)
        _ = try await engine.load(
            source: .custom(DataIOReader(data: data), formatHint: "mp4"),
            options: LoadOptions(dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus, autoplay: false))
        #expect(engine.sourceDVProfile == 8)
        #expect(engine.sessionDolbyVisionHandling == .automatic)
        #expect(engine.nativeVideoSession?.dolbyVisionHandling == .automatic)
        #expect(engine.nativeVideoSession?.masterCarriesSupplementalCodecs == true)
        #expect(engine.sourceCarriesHDR10PlusMetadata == false)
    }

    @Test("Software host honors resolved handling for dual-metadata vs single-format")
    func softwareHostResolved() async throws {
        let engine = try DaxEngine()
        defer { engine.stop() }
        var options = LoadOptions(dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus, autoplay: false)
        options.preferredDecodePath = .software

        let dual = try makeFixture(profile: 8, compat: 1, includeHDR10Plus: true)
        _ = try await engine.load(source: .custom(DataIOReader(data: dual), formatHint: "mp4"), options: options)
        #expect(engine.softwareHost?.dolbyVisionHandling == .baseLayerOnly)

        let single = try makeFixture(profile: 8, compat: 1, includeHDR10Plus: false)
        _ = try await engine.load(source: .custom(DataIOReader(data: single), formatHint: "mp4"), options: options)
        #expect(engine.softwareHost?.dolbyVisionHandling == .automatic)
    }

    @Test("Reload route-change check respects ST 2094-40 carriage")
    func reloadHandlingChange() {
        let auto = LoadOptions(dolbyVisionHandling: .automatic)
        let hdr10Plus = LoadOptions(dolbyVisionHandling: .baseLayerOnlyWhenHDR10Plus)
        let baseOnly = LoadOptions(dolbyVisionHandling: .baseLayerOnly)
        let field = ["dolbyVisionHandling"]
        #expect(SessionOptionCorrection.handlingChangeKeepsRoute(
            applied: field, current: auto, proposed: hdr10Plus, routedProfile: 8, carriesHDR10Plus: false))
        #expect(!SessionOptionCorrection.handlingChangeKeepsRoute(
            applied: field, current: auto, proposed: hdr10Plus, routedProfile: 8, carriesHDR10Plus: true))
        #expect(SessionOptionCorrection.handlingChangeKeepsRoute(
            applied: field, current: baseOnly, proposed: hdr10Plus, routedProfile: 8, carriesHDR10Plus: true))
    }
}
