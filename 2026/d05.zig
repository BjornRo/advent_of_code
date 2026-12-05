const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const utils = @import("_utils.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    const input = try utils.readFileData(io, gpa, "d05.txt");
    defer gpa.free(input.data);

    var operations: std.ArrayList(ControlPanel) = .empty;
    defer operations.deinit(gpa);

    var iter = std.mem.splitScalar(u8, input.data, ' ');
    while (iter.next()) |raw_token| try operations.append(gpa, .parse(raw_token));

    const result = try solver(gpa, operations.items);
    std.debug.print("Part 1: {d}\n", .{result.p1});
    std.debug.print("Part 2: {d}\n", .{result.p2});
}

const ControlPanel = union(enum) {
    value: u8,
    mul: u8,
    div: u8,
    replace: struct { a: u8, b: u8 },
    oct,
    bskp,

    fn parse(string: []const u8) @This() {
        var index: usize = 0;
        var first_number: u8 = 0;
        var second_number: u8 = 0;
        var operation: u8 = 0;

        sw: switch (string[index]) {
            '[' => {
                index += 1;
                continue :sw string[index];
            },
            '0'...'9' => {
                if (operation == '-')
                    second_number = string[index]
                else
                    first_number = string[index];

                index += 1;
                continue :sw string[index];
            },
            '*' => {
                operation = '*';
                index += 1;
                continue :sw string[index];
            },
            '/' => {
                operation = '/';
                index += 1;
                continue :sw string[index];
            },
            '-' => {
                operation = '-';
                index += 1;
                continue :sw string[index];
            },
            'o' => return .oct,
            'b' => return .bskp,
            ']' => {
                return switch (operation) {
                    '*' => .{ .mul = first_number - '0' },
                    '/' => .{ .div = first_number - '0' },
                    '-' => .{ .replace = .{ .a = first_number - '0', .b = second_number - '0' } },
                    else => .{ .value = first_number - '0' },
                };
            },
            else => { // '>'
                index += 1;
                continue :sw string[index];
            },
        }
    }
};

fn replaceDigits(n: usize, from: usize, to: usize) usize {
    if (n == 0) return if (from == 0) to else 0;

    var num = n;
    var result: usize = 0;
    var multiplier: usize = 1;

    while (num > 0) : (num /= 10) {
        const digit = num % 10;
        result += (if (digit == from) to else digit) * multiplier;
        multiplier *= 10;
    }

    return result;
}

fn toOctal(n: usize) usize {
    var num = n;
    var result: usize = 0;
    var multiplier: usize = 1;

    while (num > 0) : (num /= 8) {
        result += (num % 8) * multiplier;
        multiplier *= 10;
    }

    return result;
}

fn digits(n: usize) usize {
    var x = n;
    var count: usize = 1;
    while (x >= 10) : (x /= 10) count += 1;
    return count;
}

fn apply(gpa: Allocator, operation: ControlPanel, value: usize) !usize {
    var new_value = value;

    switch (operation) {
        .value => |v| {
            const s = try std.fmt.allocPrint(gpa, "{d}", .{new_value});
            defer gpa.free(s);

            if (s[0] == '0') {
                s[0] = v + '0';
                new_value = try std.fmt.parseInt(usize, s, 10);
            } else {
                const sv = try std.fmt.allocPrint(gpa, "{s}{d}", .{ s, v });
                defer gpa.free(sv);

                new_value = try std.fmt.parseInt(usize, sv, 10);
            }
        },
        .mul => |v| new_value *= v,
        .div => |v| new_value /= v,
        .replace => |v| new_value = replaceDigits(new_value, v.a, v.b),
        .oct => new_value = toOctal(new_value),
        .bskp => {
            const s = try std.fmt.allocPrint(gpa, "{d}", .{new_value});
            defer gpa.free(s);

            new_value = if (s.len == 1) 0 else try std.fmt.parseInt(usize, s[0 .. s.len - 1], 10);
        },
    }

    return new_value;
}

const Map = std.AutoArrayHashMapUnmanaged(usize, void);
const Memo = std.AutoArrayHashMapUnmanaged(struct { value: usize, presses: u8 }, void);

fn presser(
    gpa: Allocator,
    max_presses: usize,
    operations: []const ControlPanel,
    value: usize,
    presses: u8,
    map: *Map,
    memo: *Memo,
) !usize {
    var total: usize = 0;

    if (presses > 0) try map.put(gpa, value, {});
    if (presses == max_presses) return 0;

    {
        const gop = try memo.getOrPut(gpa, .{ .value = value, .presses = presses });
        if (gop.found_existing) return 0;
    }

    for (operations) |operation| {
        const new_value = try apply(gpa, operation, value);
        if (max_presses != 3 and digits(new_value) > 4) continue;

        total += try presser(gpa, max_presses, operations, new_value, presses + 1, map, memo);
    }

    return total;
}

pub fn solver(gpa: Allocator, operations: []const ControlPanel) !struct { p1: usize, p2: usize } {
    var map: Map = .empty;
    var memo: Memo = .empty;
    defer {
        map.deinit(gpa);
        memo.deinit(gpa);
    }

    var part1_value: usize = 0;
    var last_value: usize = 0;
    var max_presses: u8 = 3;
    while (true) {
        _ = try presser(gpa, max_presses, operations, 0, 0, &map, &memo);
        var total: usize = 0;
        for (map.keys()) |v| total += v;

        if (max_presses == 3) part1_value = total;
        if (total == last_value) return .{ .p1 = part1_value, .p2 = total };

        last_value = total;
        max_presses += 1;
        memo.clearRetainingCapacity();
    }
}
