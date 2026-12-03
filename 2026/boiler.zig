const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const utils = @import("_utils.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    const input = try utils.readFileData(io, gpa, "d01t.txt");
    defer gpa.free(input.data);

    std.debug.print("{s}\n", .{input});
}

pub fn part1(data: []16) !usize {
    _ = data; // autofix

}
