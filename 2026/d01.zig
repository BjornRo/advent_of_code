const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const utils = @import("_utils.zig");

const MT = struct { index: u16, count: u16 };

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    const input = try utils.readFileData(io, gpa, "d01.txt");
    defer gpa.free(input.data);

    var list: std.ArrayList(u16) = try .initCapacity(gpa, input.rows);
    defer list.deinit(gpa);

    var max: u16 = 0;

    var iter = std.mem.splitScalar(u8, input.data, '\n');
    while (iter.next()) |elem| {
        const value = try std.fmt.parseInt(u16, elem, 10);
        list.appendAssumeCapacity(value);
        max = @max(max, value);
    }

    var freq: std.MultiArrayList(MT) = .empty;
    defer freq.deinit(gpa);

    try freq.resize(gpa, @as(usize, max) + 1);

    for (freq.items(.index), 0..) |*index, i| index.* = @truncate(i);
    @memset(freq.items(.count), 0);

    const counts = freq.items(.count);
    for (list.items) |value| counts[value] += 1;

    freq.sort(@as(struct {
        counts: []const u16,

        pub fn lessThan(ctx: @This(), a: usize, b: usize) bool {
            return ctx.counts[a] > ctx.counts[b];
        }
    }, .{ .counts = freq.items(.count) }));

    std.debug.print("Part 1: {d}\n", .{part1(freq.items(.index))});
    std.debug.print("Part 2: {d}\n", .{part2(freq)});
}

pub fn part1(data: []u16) usize {
    const arr: @Vector(3, u32) = data[0..3].*;
    return @reduce(.Mul, arr);
}

pub fn part2(data: std.MultiArrayList(MT)) usize {
    const first_zero = std.mem.findScalar(u16, data.items(.count), 0) orelse unreachable;

    const arr: @Vector(3, u32) = data.items(.index)[first_zero - 3 .. first_zero][0..3].*;
    return @reduce(.Mul, arr);
}
