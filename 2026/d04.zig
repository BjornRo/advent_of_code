const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const utils = @import("_utils.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    const input = try utils.readFileData(io, gpa, "d04.txt");
    defer gpa.free(input.data);

    std.debug.print("Part 1: {d}\n", .{try part1(gpa, input.data)});
    std.debug.print("Part 2: {d}\n", .{try part2(gpa, input.data)});
}

fn fits(barcode: []const u8, pattern: []const u8) ?usize {
    if (pattern.len == 0) return null;

    for (barcode, 0..) |bc, i| {
        const pc = pattern[i % pattern.len];
        if (bc != '?' and pc != '?' and bc != pc) return null;
    }

    return pattern.len;
}

fn generator(barcode: []const u8, pattern: *std.ArrayList(u8), min_result: *?usize) void {
    if (pattern.items.len > barcode.len) return;
    if (min_result.*) |r| if (pattern.items.len >= r) return;

    if (pattern.items.len != 0)
        if (fits(barcode, pattern.items)) |value| {
            if (min_result.*) |r| {
                if (value < r) min_result.* = value;
            } else {
                min_result.* = value;
            }
            return;
        };

    for ("roygbv") |c| {
        pattern.appendAssumeCapacity(c);
        if (validate(barcode, pattern.items)) {
            generator(barcode, pattern, min_result);
        }
        pattern.items.len -= 1;
    }
}

fn validate(barcode: []const u8, generated: []const u8) bool {
    for (generated, 0..) |c, i| {
        const bc = barcode[i];
        if (bc != '?' and bc != c) return false;
    }
    return true;
}

pub fn part1(gpa: Allocator, barcodes: []const u8) !usize {
    var pattern: std.ArrayList(u8) = try .initCapacity(gpa, 100);
    defer pattern.deinit(gpa);

    var total: usize = 0;
    var iter = std.mem.splitScalar(u8, barcodes, '\n');
    while (iter.next()) |barcode| {
        defer pattern.clearRetainingCapacity();
        var min_result: ?usize = null;
        generator(barcode, &pattern, &min_result);
        total += min_result.?;
    }

    return total;
}

pub fn part2(gpa: Allocator, barcode: []const u8) !usize {
    var megacode: std.ArrayList(u8) = try .initCapacity(gpa, barcode.len);
    defer megacode.deinit(gpa);

    for (barcode) |c| if (c != '\n') megacode.appendAssumeCapacity(c);

    for (1..megacode.items.len + 1) |i| {
        const slice = megacode.items[0..i];
        if (fits(megacode.items, slice)) |_| {
            for (slice) |c| {
                if (c != '?') break;
            } else continue;

            return i;
        }
    }

    @panic("Something went wrong");
}
