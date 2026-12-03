const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const utils = @import("_utils.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;

    const input = try utils.readFileData(io, init.arena.allocator(), "d02.txt");

    std.debug.print("Part 1: {d}\n", .{part1(input.data)});
    std.debug.print("Part 2: {d}\n", .{try part2(init.arena.allocator(), input.data)});
}

const pattern: []const u8 = "roygbv";

const NewStep = struct { new_index: u16, steps: u16 };
fn nextStep(index: usize, target_tile: u8) NewStep {
    if (pattern[index] != target_tile) if (std.mem.findScalar(u8, pattern[index..], target_tile)) |found|
        return .{ .new_index = @truncate(@mod(found + index, pattern.len)), .steps = @truncate(found) };

    const next = std.mem.findScalar(u8, pattern, target_tile) orelse @panic(":(");
    return .{ .new_index = @truncate(next), .steps = @truncate(pattern.len - index + next) };
}

pub fn part1(program: []const u8) usize {
    var steps: usize = 0;
    var index: usize = 0;
    for (program) |target| {
        const step = nextStep(index, target);
        steps += step.steps;
        index = step.new_index;
    }

    return steps;
}

pub fn part2(arena: Allocator, program: []const u8) !usize {
    const Candidate = struct {
        pc_index: usize,
        new_step: NewStep,
        fn lessThan(_: void, a: @This(), b: @This()) bool {
            return a.new_step.steps > b.new_step.steps;
        }
    };

    var program_list: std.ArrayList(u8) = try .initCapacity(arena, program.len);
    for (program) |e| program_list.appendAssumeCapacity(e);

    var new_program: std.ArrayList(u8) = try .initCapacity(arena, program.len);

    var candidates: std.ArrayList(Candidate) = try .initCapacity(arena, 6);
    var visited: std.bit_set.Integer(6) = .empty;
    var index: usize = 0;
    while (program_list.items.len != 0) {
        defer {
            candidates.clearRetainingCapacity();
            visited.unsetAll();
        }

        for (program_list.items, 0..) |e, i| {
            {
                const char_index: u3 = switch (e) {
                    'r' => 0,
                    'o' => 1,
                    'y' => 2,
                    'g' => 3,
                    'b' => 4,
                    else => 5,
                };
                if (visited.isSet(char_index)) continue;
                visited.set(char_index);
            }
            const new_step = nextStep(index, e);
            candidates.appendAssumeCapacity(.{ .pc_index = i, .new_step = new_step });
        }

        std.mem.sort(Candidate, candidates.items, {}, Candidate.lessThan);

        const best_step = candidates.items[0];
        new_program.appendAssumeCapacity(program_list.swapRemove(best_step.pc_index));
        index = best_step.new_step.new_index;
    }

    return part1(new_program.items);
}
