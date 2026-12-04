const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;

const default_in_folder = "in";
const default_buf_size = 4096;

pub fn readFileData(io: Io, allocator: Allocator, filepath: []const u8) !struct { data: []u8, rows: usize } {
    const target = try Io.Dir.openDir(.cwd(), io, default_in_folder, .{});
    defer target.close(io);

    const file = try target.openFile(io, filepath, .{ .mode = .read_only });
    defer file.close(io);

    var read_buf: [default_buf_size]u8 = undefined;
    var reader = file.reader(io, &read_buf);

    var output = try allocator.alloc(u8, try file.length(io));
    errdefer allocator.free(output);

    var write_index: usize = 0;
    var rows: usize = 0;
    while (true) {
        const chunk = reader.interface.peekGreedy(1) catch |err| switch (err) {
            error.EndOfStream => break,
            else => return err,
        };

        for (chunk) |byte| {
            if (byte == '\r') continue;

            output[write_index] = byte;
            write_index += 1;
            if (byte == '\n') rows += 1;
        }

        reader.interface.toss(chunk.len);
    }

    if (output[write_index - 1] == '\n') write_index -= 1 else rows += 1;

    const result = output[0..write_index];
    if (allocator.resize(output, write_index))
        return .{ .data = result, .rows = rows };

    return .{ .data = try allocator.realloc(output, write_index), .rows = rows };
}
