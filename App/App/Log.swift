import os

enum Log {
    static let app = Logger(subsystem: "com.niklascarlsen.halo", category: "app")
    static let backing = Logger(subsystem: "com.niklascarlsen.halo", category: "backing")
    static let dimming = Logger(subsystem: "com.niklascarlsen.halo", category: "dimming")
}
