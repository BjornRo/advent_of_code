const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const utils = @import("_utils.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.arena.allocator();

    const input = try utils.readFileData(io, gpa, "d03.txt");
    const matrix = try gpa.alloc([]const u8, input.rows);

    var index: usize = 0;
    var iter = std.mem.splitScalar(u8, input.data, '\n');
    while (iter.next()) |row| {
        matrix[index] = row;
        index += 1;
    }

    std.debug.print("{d}\n", .{try part1(init.gpa, matrix)});
    std.debug.print("{d}\n", .{try part2(init.gpa, matrix)});
}

fn squareFinder(gpa: Allocator, matrix: [][]const u8, row: u32, col: u32) !usize {
    const Dir = enum { N, S, E };
    const State = struct { edge_len: ?usize = null, col: u32, row: u32, dir: Dir };
    var stack: std.ArrayList(State) = .empty;
    defer stack.deinit(gpa);
    try stack.append(gpa, .{ .col = col, .row = row, .dir = .S });

    const row_max = matrix.len;
    const col_max = matrix[0].len;

    var squares: usize = 0;
    while (stack.pop()) |state_value| {
        var state = state_value;
        const start_row: isize = state.row;
        const start_col: isize = state.col;

        switch (state.dir) {
            .S => {
                while (true) {
                    state.row += 1;
                    if (state.row >= row_max) break;
                    if (matrix[state.row][state.col] == '#')
                        try stack.append(gpa, .{
                            .edge_len = @abs(start_row - state.row),
                            .col = @intCast(state.col),
                            .row = @intCast(state.row),
                            .dir = .E,
                        });
                }
            },
            .E => {
                while (true) {
                    state.col += 1;
                    if (state.col >= col_max) break;
                    const steps = @abs(start_col - state.col);
                    if (matrix[state.row][state.col] == '#' and steps == state.edge_len)
                        try stack.append(gpa, .{
                            .edge_len = state.edge_len,
                            .col = @intCast(state.col),
                            .row = @intCast(state.row),
                            .dir = .N,
                        });
                }
            },
            .N => {
                while (true) {
                    if (state.row == 0) break;
                    state.row -= 1;
                    const steps = @abs(start_row - state.row);
                    if (matrix[state.row][state.col] == '#' and steps == state.edge_len)
                        squares += 1;
                }
            },
        }
    }
    return squares;
}

pub fn part1(gpa: Allocator, matrix: [][]const u8) !usize {
    var total: usize = 0;
    for (0..matrix.len) |row| for (0..matrix[row].len) |col| {
        if (matrix[row][col] != '#') continue;

        total += try squareFinder(gpa, matrix, @truncate(row), @truncate(col));
    };
    return total;
}

pub fn part2(gpa: Allocator, matrix: [][]const u8) !usize {
    const Coord = std.math.Complex(i32);
    var all_coords: std.AutoArrayHashMapUnmanaged(Coord, void) = .empty;
    defer all_coords.deinit(gpa);

    var total: usize = 0;

    for (0..matrix.len) |row| for (0..matrix[row].len) |col|
        if (matrix[row][col] == '#') try all_coords.put(gpa, .{
            .im = @intCast(row),
            .re = @intCast(col),
        }, {});

    const slice = all_coords.keys();
    for (slice, 0..) |a, i| for (slice[i + 1 ..]) |b| {
        const left = b.sub(a).mul(.{ .re = 0, .im = 1 });
        const left_ = a.add(left);
        if (left_.im > a.im and all_coords.contains(b.add(left)) and all_coords.contains(left_))
            total += 1;
    };
    return total;
}
