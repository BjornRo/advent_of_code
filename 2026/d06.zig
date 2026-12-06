const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const utils = @import("_utils.zig");

const IdType = u16;
const IdList = std.ArrayList(IdType);
const Graph = std.AutoArrayHashMapUnmanaged(IdType, IdList);

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    const input = try utils.readFileData(io, gpa, "d06.txt");
    defer gpa.free(input.data);

    var graph: Graph = .empty;
    defer {
        for (graph.values()) |*neighbors| neighbors.deinit(gpa);

        graph.deinit(gpa);
    }

    var iter = std.mem.splitScalar(u8, input.data, '\n');
    while (iter.next()) |row| {
        var parsed = try parse(gpa, row);
        defer parsed.neighbors.deinit(gpa);

        const entry = try graph.getOrPut(gpa, parsed.id);
        if (!entry.found_existing) entry.value_ptr.* = .empty;
        try entry.value_ptr.appendSlice(gpa, parsed.neighbors.items);

        for (parsed.neighbors.items) |neighbor| {
            const neighbor_entry = try graph.getOrPut(gpa, neighbor);
            if (!neighbor_entry.found_existing) neighbor_entry.value_ptr.* = .empty;
            try neighbor_entry.value_ptr.append(gpa, parsed.id);
        }
    }

    // std.debug.print("{d}\n", .{try part1(gpa, &graph)});
    std.debug.print("{any}\n", .{try part2(gpa, &graph)});
}

fn parse(gpa: Allocator, row: []const u8) !struct { id: IdType, neighbors: IdList } {
    const split = std.mem.findScalar(u8, row, '-').?;

    var neighbors: IdList = .empty;
    errdefer neighbors.deinit(gpa);

    var iter = std.mem.splitScalar(u8, row[split + 1 ..], ',');
    while (iter.next()) |neighbor|
        try neighbors.append(gpa, try std.fmt.parseInt(IdType, neighbor, 10));

    return .{ .id = try std.fmt.parseInt(IdType, row[0..split], 10), .neighbors = neighbors };
}

const Direction = enum { N, NE, E, SE, S, SW, W, NW };
const Directions = struct { total: Direction, a: Direction, b: Direction };
fn getDirection(grid: *Grid, origin: IdType, a: IdType, b: IdType) ?Directions {
    const origin_pos = grid.get(origin).?;
    const a_pos = grid.get(a).?;
    const b_pos = grid.get(b).?;

    const get_direction = struct {
        fn call(dx: isize, dy: isize) ?Direction {
            if (dx == 0 and dy > 0) return .S;
            if (dx == 0 and dy < 0) return .N;
            if (dx > 0 and dy == 0) return .E;
            if (dx < 0 and dy == 0) return .W;

            if (dx > 0 and dy > 0) return .SE;
            if (dx > 0 and dy < 0) return .NE;
            if (dx < 0 and dy > 0) return .SW;
            if (dx < 0 and dy < 0) return .NW;

            return null;
        }
    }.call;

    const dx_a = a_pos[0] - origin_pos[0];
    const dy_a = a_pos[1] - origin_pos[1];

    const dx_b = b_pos[0] - origin_pos[0];
    const dy_b = b_pos[1] - origin_pos[1];

    const dir_a = get_direction(dx_a, dy_a);
    const dir_b = get_direction(dx_b, dy_b);
    if (dir_a == null or dir_b == null) return null;

    const total: Direction = if (dy_a != 0 and dy_b != 0)
        (if (dy_a > 0) .S else .N)
    else if (dx_a != 0 and dx_b != 0)
        (if (dx_a > 0) .E else .W)
    else
        unreachable;

    return .{ .total = total, .a = dir_a.?, .b = dir_b.? };
}

fn countNeighbors(grid: *Grid, id: IdType) u8 {
    const pos = grid.get(id).?;
    var count: u8 = 0;

    for (grid.values()) |p|
        if (@abs(p[0] - pos[0]) + @abs(p[1] - pos[1]) == 1) {
            count += 1;
        };

    return count;
}

const Paths = struct {
    items: [2]?IdList = .{ null, null },

    pub fn deinit(self: *Paths, gpa: Allocator) void {
        for (&self.items) |*path|
            if (path.*) |*p| {
                p.deinit(gpa);
                path.* = null;
            };
    }
};

const Neighbors = [2]IdType;
fn bfs(gpa: Allocator, graph: *Graph, start: IdType, target: IdType) !Neighbors {
    var result: Neighbors = .{ 0, 0 };

    var queue: std.ArrayList(IdType) = .empty;
    defer queue.deinit(gpa);

    var distances: std.AutoHashMapUnmanaged(IdType, usize) = .empty;
    defer distances.deinit(gpa);

    try queue.append(gpa, target);
    try distances.put(gpa, target, 0);

    var head: usize = 0;
    while (head < queue.items.len) {
        const current = queue.items[head];
        head += 1;

        const distance = distances.get(current).?;
        const neighbors = graph.get(current).?;

        for (neighbors.items) |next| {
            if (distances.contains(next)) continue;

            try distances.put(gpa, next, distance + 1);
            try queue.append(gpa, next);
        }
    }

    var shortest_distance: ?usize = null;
    for (graph.get(start).?.items) |neighbor| {
        const distance = distances.get(neighbor) orelse continue;

        if (shortest_distance == null or distance < shortest_distance.?) {
            shortest_distance = distance;
            result = .{ neighbor, 0 };
        } else if (distance == shortest_distance.? and result[1] == 0) {
            result[1] = neighbor;
        }
    }

    return result;
}

fn findTwoNodes(grid: *Grid, graph: *Graph, origin: IdType) Neighbors {
    const nodes = grid.keys();
    const neighbors = graph.get(origin) orelse unreachable;

    var result: Neighbors = .{ 0, 0 };
    var count: usize = 0;

    for (nodes) |node| {
        if (node == origin) continue;

        for (neighbors.items) |neighbor| {
            if (neighbor == node) break;
        } else {
            result[count] = node;
            count += 1;
            if (count == 2) return result;
        }
    }
    unreachable;
}

fn findOverlap(a: Neighbors, b: Neighbors) ?IdType {
    inline for (0..2) |i| inline for (0..2) |j| {
        if (a[i] != 0 and a[i] == b[j]) return a[i];
    };

    return null;
}

fn offset(direction: Direction) struct { isize, isize } {
    return switch (direction) {
        .N => .{ 0, -1 },
        .NE => .{ 1, -1 },
        .E => .{ 1, 0 },
        .SE => .{ 1, 1 },
        .S => .{ 0, 1 },
        .SW => .{ -1, 1 },
        .W => .{ -1, 0 },
        .NW => .{ -1, -1 },
    };
}

fn getMissingDirection(directions: []const Direction) Direction {
    for ([_]Direction{ .N, .E, .S, .W }) |candidate| {
        for (directions) |direction| {
            if (direction != candidate) break;
        } else return candidate;
    }
    unreachable;
}

const Grid = std.AutoArrayHashMapUnmanaged(IdType, struct { isize, isize });
pub fn part2(gpa: Allocator, graph: *Graph) !struct { isize, isize } {
    var grid: Grid = .empty;
    defer grid.deinit(gpa);

    try grid.put(gpa, 1, .{ 47, 30 });
    try grid.put(gpa, 2, .{ 29, 59 });
    try grid.put(gpa, 3, .{ 56, 35 });

    for (0..200) |_| {
        const nodes = try gpa.dupe(IdType, grid.keys());
        defer gpa.free(nodes);

        for (nodes) |origin| {
            if (countNeighbors(&grid, origin) == 4) continue;
            const node_a, const node_b = findTwoNodes(&grid, graph, origin);

            const neighbors_a = try bfs(gpa, graph, origin, node_a);
            const neighbors_b = try bfs(gpa, graph, origin, node_b);

            if (getDirection(&grid, origin, node_a, node_b)) |direction| {
                // std.debug.print("Neighbors: {any},{any}\n", .{ neighbors_a, neighbors_b });
                // std.debug.print("Dir: {any}\n", .{direction});
                // std.debug.print("Origin: {} | N: {any},{any}\n", .{ origin, node_a, node_b });
                // std.debug.print("Origin: {} | N: {any},{any}\n", .{ grid.get(origin).?, grid.get(node_a).?, grid.get(node_b).? });

                if (findOverlap(neighbors_a, neighbors_b)) |overlap| {
                    const other_a = if (neighbors_a[0] == overlap) neighbors_a[1] else neighbors_a[0];
                    const other_b = if (neighbors_b[0] == overlap) neighbors_b[1] else neighbors_b[0];
                    const origin_pos = grid.get(origin).?;

                    for ([_]struct { IdType, Direction }{
                        .{ overlap, direction.total },
                        .{ other_a, direction.a },
                        .{ other_b, direction.b },
                    }) |entry| {
                        if (entry.@"0" == 0) continue;
                        const delta = offset(entry.@"1");
                        try grid.put(gpa, entry.@"0", .{
                            origin_pos.@"0" + delta.@"0",
                            origin_pos.@"1" + delta.@"1",
                        });
                        if (entry.@"0" == 2026) {
                            return grid.get(entry.@"0").?;
                        }
                    }
                }
            }
        }
    }

    return .{ 0, 0 };
}

pub fn part1(gpa: Allocator, graph: *Graph) !IdType {
    var corners: IdList = try .initCapacity(gpa, 4);
    defer corners.deinit(gpa);

    for (graph.keys(), graph.values()) |k, v|
        if (v.items.len == 2) corners.appendAssumeCapacity(k);

    std.mem.sort(IdType, corners.items, {}, std.sort.desc(IdType));

    var visited: std.AutoHashMapUnmanaged(IdType, void) = .empty;
    defer visited.deinit(gpa);

    var current: IdList = try .initCapacity(gpa, graph.count());
    defer current.deinit(gpa);
    var next: IdList = try .initCapacity(gpa, graph.count());
    defer next.deinit(gpa);

    var iter = graph.iterator();
    while (iter.next()) |entry| {
        if (entry.value_ptr.items.len != 4) continue;

        current.clearRetainingCapacity();
        next.clearRetainingCapacity();
        visited.clearRetainingCapacity();

        current.appendAssumeCapacity(entry.key_ptr.*);
        try visited.put(gpa, entry.key_ptr.*, {});
        while (current.items.len > 0) {
            while (current.pop()) |elem| {
                for (graph.get(elem).?.items) |neighbor| {
                    const result = try visited.getOrPut(gpa, neighbor);
                    if (result.found_existing) continue;

                    next.appendAssumeCapacity(neighbor);
                }
            }
            if (next.items.len == corners.items.len) {
                std.mem.sort(IdType, next.items, {}, std.sort.desc(IdType));
                if (std.mem.eql(IdType, next.items, corners.items))
                    return entry.key_ptr.*;
            }
            std.mem.swap(IdList, &current, &next);

            next.clearRetainingCapacity();
        }
    }
    unreachable;
}
