const std = @import("std");
const server = @import("server.zig");

pub fn main(init: std.process.Init) !void {
    const allocator = init.gpa;
    const io = init.io;

    try server.serverInit("0.0.0.0", 8080, allocator, io);
}
