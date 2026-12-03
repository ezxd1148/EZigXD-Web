const std = @import("std");

pub fn serverInit(hostname: []const u8, port: u16, allocator: std.mem.Allocator, io: std.Io) !void {
    const address = try std.Io.net.IpAddress.parse(hostname, port);

    var server = try address.listen(io, .{ .reuse_address = true });
    defer server.deinit(io);

    while (true) {
        const stream = try server.accept(io);

        const t = try std.Thread.spawn(.{ .allocator = allocator }, handleConnection, .{ stream, allocator, io });
        t.detach();
    }
}

fn handleConnection(stream: std.Io.net.Stream, allocator: std.mem.Allocator, io: std.Io) !void {
    defer stream.close(io);

    var read_buf: [1024]u8 = undefined;
    var write_buf: [1024]u8 = undefined;

    var reader = stream.reader(io, &read_buf);
    var writer = stream.writer(io, &write_buf);

    var server = std.http.Server.init(&reader.interface, &writer.interface);

    while (true) {
        var request = server.receiveHead() catch |err| switch (err) {
            error.HttpConnectionClosing => break,
            else => {
                // silently break IMPORTANT NOTE here
                break;
            },
        };

        // route
        if (request.head.method == .GET and std.mem.eql(u8, request.head.target, "/")) {
            // index file
            const site = try fetchSite("index.html", allocator, io);
            try request.respond(site, .{});
        }

        if (request.head.method == .GET and std.mem.eql(u8, request.head.target, "/about")) {
            const site = try fetchSite("about.html", allocator, io);
            try request.respond(site, .{});
        }

        if (request.head.method == .GET and std.mem.eql(u8, request.head.target, "/style.css")) {
            // I think this is not good practice, directory moving
            const site = try fetchSite("../static/style.css", allocator, io);
            try request.respond(site, .{});
        }
    }
}

fn fetchSite(filename: []const u8, allocator: std.mem.Allocator, io: std.Io) ![]u8 {
    const cwd = std.Io.Dir.cwd();
    const path = try cwd.openDir(io, "src/templates", .{});

    const site = try path.openFile(io, filename, .{ .mode = .read_only });

    var read_buf: [1024]u8 = undefined;
    var buf: [1024]u8 = undefined;

    var reader = site.reader(io, &read_buf);
    const n = try reader.interface.readSliceShort(&buf);

    return allocator.dupe(u8, buf[0..n]);
}
