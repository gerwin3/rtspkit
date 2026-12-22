const std = @import("std");

const Nalu = @import("Nalu.zig");

pub const Codec = enum {
    h264,
    h265,
};

pub const ParameterSets = union(Codec) {
    h264: struct {
        sps: ?Nalu = null,
        pps: ?Nalu = null,
    },
    h265: struct {
        vps: ?Nalu = null,
        sps: ?Nalu = null,
        pps: ?Nalu = null,
    },

    pub const ParseError = error{
        InvalidVPS,
        InvalidSPS,
        InvalidPPS,
    };

    pub fn parse_h264(sps_raw_opt: ?[]const u8, pps_raw_opt: ?[]const u8) ParseError!ParameterSets {
        const sps = if (sps_raw_opt) |sps_raw| (Nalu.parse_h264_sps(sps_raw) catch return ParseError.InvalidSPS) else null;
        const pps = if (pps_raw_opt) |pps_raw| (Nalu.parse_h264_pps(pps_raw) catch return ParseError.InvalidPPS) else null;
        return .{ .h264 = .{ .sps = sps, .pps = pps } };
    }

    pub fn parse_h265(vps_raw_opt: ?[]const u8, sps_raw_opt: ?[]const u8, pps_raw_opt: ?[]const u8) ParseError!ParameterSets {
        const vps = if (vps_raw_opt) |vps_raw| (Nalu.parse_h265_vps(vps_raw) catch return ParseError.InvalidVPS) else null;
        const sps = if (sps_raw_opt) |sps_raw| (Nalu.parse_h265_sps(sps_raw) catch return ParseError.InvalidSPS) else null;
        const pps = if (pps_raw_opt) |pps_raw| (Nalu.parse_h265_pps(pps_raw) catch return ParseError.InvalidPPS) else null;
        return .{ .h265 = .{ .vps = vps, .sps = sps, .pps = pps } };
    }

    pub const ParseBase64Error = ParseError || ParseParameterSetBase64Error;

    pub fn parse_h264_base64(sps_base64_opt: ?[]const u8, sps_buffer: []u8, pps_base64_opt: ?[]const u8, pps_buffer: []u8) ParseBase64Error!ParameterSets {
        const sps = if (sps_base64_opt) |sps_base64| (Nalu.parse_h264_sps(try parse_base64(sps_base64, sps_buffer)) catch return ParseError.InvalidSPS) else null;
        const pps = if (pps_base64_opt) |pps_base64| (Nalu.parse_h264_pps(try parse_base64(pps_base64, pps_buffer)) catch return ParseError.InvalidPPS) else null;
        return .{ .h264 = .{ .sps = sps, .pps = pps } };
    }

    pub fn parse_h265_base64(vps_base64_opt: ?[]const u8, vps_buffer: []u8, sps_base64_opt: ?[]const u8, sps_buffer: []u8, pps_base64_opt: ?[]const u8, pps_buffer: []u8) ParseBase64Error!ParameterSets {
        const vps = if (vps_base64_opt) |vps_base64| (Nalu.parse_h265_vps(try parse_base64(vps_base64, vps_buffer)) catch return ParseError.InvalidVPS) else null;
        const sps = if (sps_base64_opt) |sps_base64| (Nalu.parse_h265_sps(try parse_base64(sps_base64, sps_buffer)) catch return ParseError.InvalidSPS) else null;
        const pps = if (pps_base64_opt) |pps_base64| (Nalu.parse_h265_pps(try parse_base64(pps_base64, pps_buffer)) catch return ParseError.InvalidPPS) else null;
        return .{ .h265 = .{ .vps = vps, .sps = sps, .pps = pps } };
    }

    pub fn dupe(
        self: *const ParameterSets,
        gpa: std.mem.Allocator,
        opts: struct { ensure_annexb_prefixed: bool = false },
    ) std.mem.Allocator.Error!ParameterSets {
        return switch (self.*) {
            .h264 => |*parameter_sets_h264| ParameterSets{ .h264 = .{
                .sps = if (parameter_sets_h264.sps) |*sps| try sps.dupe(gpa, .{ .ensure_annexb_prefixed = opts.ensure_annexb_prefixed }) else null,
                .pps = if (parameter_sets_h264.pps) |*pps| try pps.dupe(gpa, .{ .ensure_annexb_prefixed = opts.ensure_annexb_prefixed }) else null,
            } },
            .h265 => |*parameter_sets_h265| ParameterSets{ .h265 = .{
                .vps = if (parameter_sets_h265.vps) |*vps| try vps.dupe(gpa, .{ .ensure_annexb_prefixed = opts.ensure_annexb_prefixed }) else null,
                .sps = if (parameter_sets_h265.sps) |*sps| try sps.dupe(gpa, .{ .ensure_annexb_prefixed = opts.ensure_annexb_prefixed }) else null,
                .pps = if (parameter_sets_h265.pps) |*pps| try pps.dupe(gpa, .{ .ensure_annexb_prefixed = opts.ensure_annexb_prefixed }) else null,
            } },
        };
    }

    pub fn deinit(self: *const ParameterSets, gpa: std.mem.Allocator) void {
        switch (self.*) {
            .h264 => |*parameter_sets_h264| {
                if (parameter_sets_h264.sps) |*sps| gpa.free(sps.slice);
                if (parameter_sets_h264.pps) |*pps| gpa.free(pps.slice);
            },
            .h265 => |*parameter_sets_h265| {
                if (parameter_sets_h265.vps) |*vps| gpa.free(vps.slice);
                if (parameter_sets_h265.sps) |*sps| gpa.free(sps.slice);
                if (parameter_sets_h265.pps) |*pps| gpa.free(pps.slice);
            },
        }
    }

    const ParseParameterSetBase64Error = error{
        Overflow,
        InvalidParameterSetBase64,
    };

    inline fn parse_base64(source: []const u8, buffer: []u8) ParseParameterSetBase64Error![]const u8 {
        var base64_decoder = std.base64.standard.Decoder;
        const size = base64_decoder.calcSizeForSlice(source) catch return ParseParameterSetBase64Error.InvalidParameterSetBase64;
        if (size > buffer.len) return ParseParameterSetBase64Error.Overflow;
        base64_decoder.decode(buffer, source) catch return ParseParameterSetBase64Error.InvalidParameterSetBase64;
        return buffer[0..size];
    }
};
