// Build with bash install.sh. The menu bar controls work without Terminal.
// Add -game for a higher window level over full-screen games.
// Add -debug after the filename for timestamped logs.
// Chrome > View > Developer > Allow JavaScript from Apple Events.
// Sends the playing YouTube or YouTube Music title and artist to LRCLIB.
@preconcurrency import AppKit

UserDefaults.standard.register(defaults: ["leadSeconds": 0.5])
var offset = UserDefaults.standard.double(forKey: "leadSeconds")
let debugEnabled = CommandLine.arguments.dropFirst().contains("-debug")
let clock = DateFormatter()
clock.dateFormat = "HH:mm:ss.SSS"
func logEvent(_ source: String, _ detail: String) {
    guard debugEnabled else { return }
    print("[\(clock.string(from: Date()))] [\(source)] \(detail)")
}
let reader = #"""
(() => {
  const url = new URL(location.href);
  const music = url.hostname === 'music.youtube.com';
  if (!music && (url.hostname !== 'www.youtube.com' || url.pathname !== '/watch')) return 'Tab navigated away';
  const v = music
    ? Array.from(document.querySelectorAll('#movie_player video, ytmusic-player video, video.html5-main-video, ytmusic-player audio'))
        .find(el => !el.paused && !el.ended) || document.querySelector('ytmusic-player video, #movie_player video, video.html5-main-video, ytmusic-player audio')
    : document.querySelector('#movie_player video');
  if (!v) return 'Waiting for video player';
  if (document.querySelector('#movie_player.ad-showing')) return 'Ad playing';
  if (v.ended) return 'Ended';
  if (v.paused) return 'Paused';
  if (!Number.isFinite(v.duration)) return 'Live stream or duration unavailable';
  if (v.seeking) return 'Seeking';
  const timing = {time:v.currentTime, duration:v.duration, rate:v.playbackRate ?? 1,
                  buffering:v.readyState < 3, sampledAt:Date.now() / 1000};
  const player = document.getElementById('movie_player');
  let data = {};
  try { data = player.getVideoData?.() || {}; } catch {}
  const text = selector => document.querySelector(selector)?.textContent?.trim() || '';
  const media = navigator.mediaSession?.metadata;
  const playerID = data.video_id || data.videoId;
  if (music) {
    const barTitle = text('ytmusic-player-bar .title');
    const byline = text('ytmusic-player-bar .byline').split(/[•·]/)[0].trim();
    const barArtist = text('ytmusic-player-bar .byline a') || byline;
    // Keep each title and artist together. The bar can lag behind the player.
    const pair = [
      ['player bar', barTitle, barArtist],
      ['media session', media?.title, media?.artist],
      ['player', data.title, data.author]
    ].find(([,t,a]) => t?.trim() && a?.trim());
    if (!pair) return 'YouTube Music: waiting for complete song details';
    const source = 'YouTube Music ' + pair[0];
    const title = pair[1].trim();
    const artist = pair[2].replace(/ - Topic$|VEVO$/i, '').trim();
    const norm = s => s.normalize('NFKC').toLowerCase().replace(/[^\p{L}\p{N}]+/gu, '');
    const playerTitle = (data.title || '').replace(/\s*[\[(](?:official\s+)?(?:audio|music video|video|lyrics?)[\])]$/i, '');
    const titleMatches = playerTitle && (norm(data.title) === norm(title) || norm(playerTitle) === norm(title) ||
      norm(playerTitle) === norm(artist + ' ' + title));
    const authorMatches = data.author && norm(data.author.replace(/ - Topic$|VEVO$/i, '')) === norm(artist);
    if (playerID && playerTitle && !titleMatches)
      return 'Switching music: waiting for title for ' + playerID;
    if (playerID && / - Topic$/i.test(data.author || '') && !authorMatches)
      return 'Switching music: waiting for artist for ' + playerID;
    const confirmed = !!(playerID && titleMatches && authorMatches);
    if (v.duration <= 0) return 'YouTube Music: waiting for duration';
    // The address bar can refer to a different album or playlist during playback.
    const id = playerID || 'music:' + artist + ':' + title;
    return JSON.stringify({id, title, artist, source, ...timing, confirmed:confirmed || undefined});
  }
  const id = url.searchParams.get('v');
  if (!id) return 'Missing v parameter in watch URL';
  if (playerID && playerID !== id) return 'Switching videos: player ' + playerID + ', URL ' + id;
  const watch = v.closest('ytd-watch-flexy') || document.querySelector('ytd-watch-flexy:not([hidden])');
  const pageID = watch?.getAttribute('video-id');
  if (!playerID && pageID && pageID !== id) return 'Switching videos: page ' + pageID + ', URL ' + id;
  const heading = text('ytd-watch-metadata h1 yt-formatted-string, #above-the-fold h1');
  const tab = document.title.replace(/^\(\d+\)\s*/, '').replace(/ - YouTube( Music)?$/, '').trim();
  const candidates = [
    ['player', playerID && data.title],
    ['page', heading],
    ['player title', data.title],
    ['tab', tab],
    ['media session', media?.title]
  ];
  const [source, rawTitle] = candidates.find(([,value]) =>
    value && value.trim() && !/^YouTube( Music)?$/i.test(value.trim())) || [];
  if (!rawTitle) return 'Missing title in player, page, tab and media session for ' + id;
  const author = (data.author || text('ytd-watch-metadata #owner #channel-name a, #upload-info #channel-name a') || media?.artist || '').trim();
  const clean = s => s.replace(/[\[(]\s*(?:official\s+)?(?:music video|video|audio|lyrics?|lyric video|visuali[sz]er|4k|hd)(?:\s+(?:4k|hd))?\s*[\])]/gi, '')
    .replace(/\s+\|\s+(?:official\s+)?(?:music video|audio|lyrics?)$/i, '').trim();
  const channel = author.replace(/ - Topic$|VEVO$/i, '').trim();
  const parts = clean(rawTitle).split(/\s+[–—-]\s+/);
  const split = parts.length > 1 && !/ - Topic$/i.test(author);
  const artist = split ? parts.shift().trim() : channel;
  const title = parts.join(' - ').trim();
  if (!title || !artist) return 'Missing title or artist for ' + id + ' via ' + source + ': ' + rawTitle;
  if (v.duration <= 0) return 'Waiting for duration of ' + id;
  return JSON.stringify({id, title, artist, source, ...timing});
})()
"""#
#if APPLESCRIPT_BASELINE
let jsLiteral = reader.replacingOccurrences(of: "\\", with: "\\\\")
    .replacingOccurrences(of: "\"", with: "\\\"")
let supportedURL = #"u starts with "https://www.youtube.com/watch?" or u starts with "https://music.youtube.com/""#
let discovery = NSAppleScript(source: """
if application "Google Chrome" is running then
    set stateText to "No YouTube or YouTube Music tab"
    set js to "\(jsLiteral)"
    tell application "Google Chrome"
        repeat with w in windows
            repeat with t in tabs of w
                set u to URL of t
                if \(supportedURL) then
                    set jsResult to execute t javascript js
                    if jsResult starts with "{" then return {jsResult, (id of w), (id of t)}
                    if stateText is "No YouTube or YouTube Music tab" then set stateText to jsResult
                end if
            end repeat
        end repeat
    end tell
    return stateText
end if
return "Chrome is closed"
""")!

// Compile once per acquisition. Chrome IDs survive changes in tab order.
func tabReader(windowID: Int, tabID: Int) -> NSAppleScript {
    NSAppleScript(source: """
    if application "Google Chrome" is running then
        set js to "\(jsLiteral)"
        tell application "Google Chrome"
            set t to tab id \(tabID) of window id \(windowID)
            set u to URL of t
            if \(supportedURL) then
                set jsResult to execute t javascript js
                return jsResult
            end if
        end tell
    end if
    return ""
    """)!
}

var cachedTab: NSAppleScript?
var idleTicks = 0
func readChrome() -> String? {
    var error: NSDictionary?
    if let cached = cachedTab {
        let raw = cached.executeAndReturnError(&error).stringValue ?? ""
        if error == nil && (raw.hasPrefix("{") || raw == "Seeking") { return raw }
        cachedTab = nil
        logEvent("cache", "Tab unavailable or idle. Searching again.")
        error = nil
    }
    if idleTicks > 0 { idleTicks -= 1; return nil }
    let result = discovery.executeAndReturnError(&error)
    if error == nil, result.numberOfItems == 3, let json = result.atIndex(1)?.stringValue {
        if let windowID = result.atIndex(2)?.int32Value, let tabID = result.atIndex(3)?.int32Value,
           windowID > 0, tabID > 0 {
            cachedTab = tabReader(windowID: Int(windowID), tabID: Int(tabID))
            logEvent("cache", "Following window \(windowID), tab \(tabID)")
        }
        return json
    }
    // Leave the overlay timer alone, but skip two out of three idle scans.
    idleTicks = 2
    return error?.description ?? result.stringValue ?? "Empty response from Chrome"
}

func testBridge() {
    var error: NSDictionary?
    for script in [discovery, tabReader(windowID: 1, tabID: 2)] {
        guard script.compileAndReturnError(&error) else { fatalError(String(describing: error)) }
    }
}
#else
// Codes from Chrome's scripting.sdef. Target a running process, never launch Chrome.
typealias AE = NSAppleEventDescriptor
func code(_ value: String) -> UInt32 {
    precondition(value.utf8.count == 4)
    return value.utf8.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
}
struct ChromeEvents {
    let pid: pid_t
    let send: (AE) throws -> AE
    init(pid: pid_t, send: @escaping (AE) throws -> AE = ChromeEvents.deliver) {
        self.pid = pid
        self.send = send
    }
    static func deliver(_ event: AE) throws -> AE {
        let reply = try event.sendEvent(options: [.waitForReply, .canInteract], timeout: 2)
        let number = reply.paramDescriptor(forKeyword: code("errn"))?.int32Value ?? 0
        guard number == 0, let result = reply.paramDescriptor(forKeyword: code("----")) else {
            let message = reply.paramDescriptor(forKeyword: code("errs"))?.stringValue ?? "Missing Chrome response"
            throw NSError(domain: "Chrome", code: Int(number), userInfo: [NSLocalizedDescriptionKey: message])
        }
        return result
    }
    func spec(_ want: String, _ form: String, _ data: AE, in parent: AE) -> AE {
        let r = AE.record()
        r.setDescriptor(AE(typeCode: code(want)), forKeyword: code("want"))
        r.setDescriptor(AE(enumCode: code(form)), forKeyword: code("form"))
        r.setDescriptor(data, forKeyword: code("seld"))
        r.setDescriptor(parent, forKeyword: code("from"))
        return r.coerce(toDescriptorType: code("obj "))!
    }
    func event(_ suite: String, _ command: String, _ object: AE) -> AE {
        let e = AE(eventClass: code(suite), eventID: code(command),
                   targetDescriptor: AE(processIdentifier: pid), returnID: -1, transactionID: 0)
        e.setParam(object, forKeyword: code("----"))
        return e
    }
    func objects(_ kind: String, in parent: AE) throws -> [AE] {
        var all = code("all ")
        let ordinal = AE(descriptorType: code("abso"), bytes: &all, length: 4)!
        let query = spec(kind, "indx", ordinal, in: parent)
        let reply = try send(event("core", "getd", query))
        if reply.descriptorType == code("obj ") { return [reply] }
        return (0..<reply.numberOfItems).compactMap { reply.atIndex($0 + 1) }
            .filter { $0.descriptorType == code("obj ") }
    }
    func evaluate(_ tab: AE) throws -> String? {
        let urlProperty = spec("prop", "prop", AE(typeCode: code("URL ")), in: tab)
        guard let url = try send(event("core", "getd", urlProperty)).stringValue,
              url.hasPrefix("https://www.youtube.com/watch?") || url.hasPrefix("https://music.youtube.com/") else { return nil }
        let js = event("CrSu", "ExJa", tab)
        js.setParam(AE(string: reader), forKeyword: code("JvSc"))
        return try send(js).stringValue
    }
    func discover() throws -> (String, AE?) {
        var state: String?
        for window in try objects("cwin", in: AE.null()) {
            for tab in try objects("CrTb", in: window) {
                guard let raw = try evaluate(tab) else { continue }
                if raw.hasPrefix("{") { return (raw, tab) }
                if state == nil { state = raw }
            }
        }
        return (state ?? "No YouTube or YouTube Music tab", nil)
    }
}
var cachedTab: (pid: pid_t, tab: AE)?
var idleTicks = 0
func readChrome() -> String? {
    if idleTicks > 0 { idleTicks -= 1; return nil }
    guard let chrome = NSRunningApplication.runningApplications(withBundleIdentifier: "com.google.Chrome")
        .first(where: { !$0.isTerminated }) else {
        cachedTab = nil
        idleTicks = 2
        return "Chrome is closed"
    }
    let bridge = ChromeEvents(pid: chrome.processIdentifier)
    do {
        if let cached = cachedTab, cached.pid == bridge.pid {
            do {
                if let raw = try bridge.evaluate(cached.tab), raw.hasPrefix("{") || raw == "Seeking" { return raw }
            } catch let error as NSError where error.code == -1728 || error.code == -1719 {
                // A tab or window disappeared between polls.
            }
        }
        cachedTab = nil
        let (raw, tab) = try bridge.discover()
        if let tab = tab {
            cachedTab = (bridge.pid, tab)
            logEvent("cache", "Following Chrome tab")
        } else { idleTicks = 2 }
        return raw
    } catch {
        cachedTab = nil
        idleTicks = 2
        return "Chrome automation (\((error as NSError).code)) • \(error.localizedDescription)"
    }
}

// Exercise the same descriptor construction with in-memory replies, without Chrome access.
func testBridge() {
    let pid = ProcessInfo.processInfo.processIdentifier
    let stub = ChromeEvents(pid: pid)
    let window = stub.spec("cwin", "ID  ", AE(string: "12"), in: AE.null())
    let tab = stub.spec("CrTb", "ID  ", AE(string: "34"), in: window)
    let list = AE.list()
    list.insert(window, at: 1)
    let tabs = AE.list()
    tabs.insert(tab, at: 1)
    var replies = [list, tabs, AE(string: "https://music.youtube.com/"), AE(string: "{}"),
                   AE(string: "https://example.org/")]
    var commands = [UInt32]()
    let mock = ChromeEvents(pid: pid) { request in
        commands.append(request.eventID)
        if request.eventID == code("ExJa") {
            precondition(request.eventClass == code("CrSu"))
            precondition(request.paramDescriptor(forKeyword: code("JvSc"))?.stringValue == reader)
        }
        return replies.removeFirst()
    }
    let (value, cached) = try! mock.discover()
    precondition(value == "{}" && cached != nil)
    let skipped = try! mock.evaluate(cached!)
    precondition(skipped == nil && replies.isEmpty)
    precondition(commands == ["getd", "getd", "getd", "ExJa", "getd"].map(code))
}
#endif

struct Playback: Decodable {
    let id, title, artist: String
    var q: String { artist + " " + title }
    var key: [String] { [id, title, artist, String(duration.rounded())] }
    let time, duration: Double
    var rate: Double? = nil
    var buffering: Bool? = nil
    var sampledAt: Double? = nil
    var source: String? = nil
    var confirmed: Bool? = nil

    func repeatsPreviousMetadata(_ previous: Playback?) -> Bool {
        guard let old = previous, id != old.id, !id.hasPrefix("music:"), !old.id.hasPrefix("music:"),
              source?.hasPrefix("YouTube Music") == true, confirmed != true else { return false }
        return normalized(title) == normalized(old.title) && normalized(artist) == normalized(old.artist)
    }
}
struct Match: Decodable {
    let duration: Double?
    let syncedLyrics, trackName, artistName: String?
    var albumName: String? = nil
    var id: Int? = nil
}
func normalized(_ name: String) -> String {
    name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        .components(separatedBy: CharacterSet.alphanumerics.inverted)
        .filter { !$0.isEmpty }.joined(separator: " ")
}
func selectMatch(_ hits: [Match], for song: Playback) -> Match? {
    let title = normalized(song.title), artist = normalized(song.artist)
    guard !title.isEmpty, !artist.isEmpty else { return nil }
    var best: Match?
    var smallestGap = 8.0
    for hit in hits {
        guard let name = hit.trackName, let by = hit.artistName, let duration = hit.duration,
              hit.syncedLyrics?.isEmpty == false else { continue }
        guard normalized(name) == title, normalized(by) == artist else {
            logEvent("match", "Skipped different title or artist: \(by) — \(name)")
            continue
        }
        let gap = abs(duration - song.duration)
        if gap < smallestGap {
            smallestGap = gap
            best = hit
        }
    }
    return best
}
func durationText(_ seconds: Double) -> String {
    let n = Int(min(99999999, max(0, seconds)))
    return String(format: "%d:%02d", n / 60, n % 60)
}
func selectionReason(_ hits: [Match], _ song: Playback) -> String {
    if hits.isEmpty { return "No results from LRCLIB" }
    let synced = hits.filter { $0.syncedLyrics?.isEmpty == false }
    if synced.isEmpty { return "No synced lyrics available" }
    let named = synced.filter {
        normalized($0.trackName ?? "") == normalized(song.title) &&
        normalized($0.artistName ?? "") == normalized(song.artist)
    }
    if named.isEmpty { return "No synced result matched both title and artist" }
    let gaps = named.compactMap { $0.duration }.map { abs($0 - song.duration) }
    guard let gap = gaps.min() else { return "Missing recording duration" }
    return String(format: "Closest duration differed by %.1f s (limit under 8 s)", gap)
}

typealias Line = (time: Double, text: String)
func parse(_ lrc: String) -> [Line] {
    var result = [Line]()
    var shift = 0.0
    for raw in lrc.split(whereSeparator: { $0.isNewline }) {
        var rest = raw[...]
        var times = [Double]()
        while rest.first == "[", let end = rest.firstIndex(of: "]") {
            let parts = rest[rest.index(after: rest.startIndex)..<end].split(separator: ":")
            guard parts.count == 2, let value = Double(parts[1]), value.isFinite else { break }
            if parts[0] == "offset" { shift = value / 1000 }
            else if let minute = Int(parts[0]) { times.append(Double(minute) * 60 + value) }
            else { break }
            rest = rest[rest.index(after: end)...]
        }
        let text = String(rest).trimmingCharacters(in: .whitespaces)
        for time in times { result.append((time, text)) }
    }
    return result.map { (time: $0.time - shift, text: $0.text) }.sorted { $0.time < $1.time }
}
func lyricFrame(_ lines: [Line], _ time: Double) -> (text: String, next: Double?) {
    let next = lines.firstIndex { $0.time > time } ?? lines.count
    return (next == 0 ? "" : lines[next - 1].text, next < lines.count ? lines[next].time : nil)
}
// Translate each Chrome sample to monotonic time. The lead is in real seconds.
struct LyricClock {
    let position, rate, anchor: Double
    let moving: Bool
    init(_ song: Playback, uptime: Double = ProcessInfo.processInfo.systemUptime,
         wallTime: Double = Date().timeIntervalSince1970) {
        position = song.time
        let speed = max(0, song.rate ?? 1)
        rate = speed
        moving = song.buffering != true && speed > 0
        anchor = uptime - min(0.4, max(0, wallTime - (song.sampledAt ?? wallTime)))
    }
    func lyricTime(at now: Double, lead: Double = offset) -> Double {
        position + rate * (lead + (moving ? max(0, now - anchor) : 0))
    }
    func delay(to timestamp: Double, at now: Double, lead: Double = offset) -> Double? {
        guard moving else { return nil }
        let wait = (timestamp - lyricTime(at: now, lead: lead)) / rate
        // A fresh browser sample will rearm longer waits. Never run far ahead of Chrome.
        guard wait > 0, now + wait <= anchor + 0.8 else { return nil }
        return wait
    }
}
func registerPlaybackTimer(_ timer: Timer) {
    RunLoop.main.add(timer, forMode: .default)
    RunLoop.main.add(timer, forMode: .eventTracking)
}
if CommandLine.arguments.contains("--test") {
    // Exercise menu tracking without launching Chrome or displaying the overlay.
    let probe = Timer(timeInterval: 0.01, repeats: false) { _ in }
    registerPlaybackTimer(probe)
    let deadline = Date(timeIntervalSinceNow: 1)
    while probe.isValid && Date() < deadline {
        _ = RunLoop.main.run(mode: .eventTracking, before: min(deadline, Date(timeIntervalSinceNow: 0.03)))
    }
    precondition(!probe.isValid, "Menu tracking timer did not fire")
    func current(_ lines: [Line], _ time: Double) -> String { lyricFrame(lines, time).text }
    let sample = parse("[offset:100]\n[00:04][00:01.20]First\n[00:02.30]Second\n[00:03.00]")
    precondition(sample.count == 4 && current(sample, 1) == "")
    precondition(current(sample, 2.25) == "Second" && current(sample, 3.2) == "")
    precondition(current(sample, 4) == "First" && current(sample, 1.15) == "First")
    let song = Playback(id: "A", title: "Test Song", artist: "Example", time: 0, duration: 200)
    let wrong = Match(duration: 200, syncedLyrics: sample[0].text, trackName: "Test Song", artistName: "Other")
    let right = Match(duration: 203, syncedLyrics: sample[0].text, trackName: "TEST SONG!", artistName: "Example")
    let record = #"{"id":42,"trackName":"Test Song","artistName":"Example","albumName":"Album","duration":200,"syncedLyrics":"[00:00]Test"}"#
    let decoded = try! JSONDecoder().decode(Match.self, from: Data(record.utf8))
    precondition(decoded.id == 42 && decoded.albumName == "Album")
    precondition(durationText(200) == "3:20")
    precondition(selectionReason([], song) == "No results from LRCLIB")
    precondition(selectionReason([wrong], song).contains("title and artist"))
    precondition(selectMatch([wrong], for: song) == nil)
    precondition(selectMatch([wrong, right], for: song)?.duration == 203)
    precondition(song.key != Playback(id: "A", title: "Next", artist: "Example", time: 0, duration: 200).key)
    var stale = Playback(id: "B", title: song.title, artist: song.artist, time: 0, duration: 200)
    stale.source = "YouTube Music player bar"
    precondition(stale.repeatsPreviousMetadata(song))
    precondition(!stale.repeatsPreviousMetadata(stale))
    stale.confirmed = true
    precondition(!stale.repeatsPreviousMetadata(song))
    var fast = Playback(id: "A", title: "Test", artist: "Example", time: 10, duration: 200)
    fast.rate = 2
    fast.sampledAt = 50
    let timing = LyricClock(fast, uptime: 5, wallTime: 50.125)
    precondition(timing.lyricTime(at: 5, lead: 0.5) == 11.25)
    precondition(timing.delay(to: 11.75, at: 5, lead: 0.5) == 0.25)
    precondition(timing.delay(to: 15, at: 5, lead: 0.5) == nil)
    fast.buffering = true
    let held = LyricClock(fast, uptime: 5, wallTime: 50)
    precondition(held.lyricTime(at: 6, lead: 0.5) == 11)
    precondition(held.delay(to: 11.5, at: 5, lead: 0.5) == nil)
    precondition(LyricClock(song, uptime: 8).lyricTime(at: 8, lead: 0.5) == 0.5)
    testBridge()
    print("Menu timer, lyrics matching, timing and Chrome bridge checks passed.")
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let overlayPanel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                    backing: .buffered, defer: false)
overlayPanel.isOpaque = false
overlayPanel.backgroundColor = .clear
overlayPanel.hasShadow = false
overlayPanel.ignoresMouseEvents = true
overlayPanel.hidesOnDeactivate = false
var gameMode = CommandLine.arguments.dropFirst().contains("-game") || UserDefaults.standard.bool(forKey: "gameMode")
overlayPanel.level = gameMode ? .screenSaver : .floating
overlayPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
if #available(macOS 13.0, *) {
    overlayPanel.collectionBehavior.insert(.canJoinAllApplications)
}
overlayPanel.animationBehavior = .none
logEvent("overlay", "Game mode \(gameMode), window level \(overlayPanel.level.rawValue)")
let label = NSTextField(wrappingLabelWithString: "")
label.font = .systemFont(ofSize: 28, weight: .semibold)
label.textColor = .white
label.alignment = .center
label.maximumNumberOfLines = 3
label.isSelectable = false
let shadow = NSShadow()
shadow.shadowColor = NSColor.black
shadow.shadowBlurRadius = 4
shadow.shadowOffset = NSSize(width: 0, height: -1)
label.shadow = shadow
overlayPanel.contentView?.addSubview(label)

var lastArea = NSRect.zero
var refreshPanel = false
let spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
    forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
) { _ in
    DispatchQueue.main.async { refreshPanel = true }
}
func show(_ text: String) {
    let area = NSScreen.main?.visibleFrame ?? .zero
    let needsRaise = gameMode && !text.isEmpty && (!overlayPanel.isVisible || !overlayPanel.isOnActiveSpace)
    guard text != label.stringValue || area != lastArea || refreshPanel || needsRaise else { return }
    lastArea = area
    refreshPanel = false
    label.stringValue = text
    guard !text.isEmpty, !area.isEmpty else {
        overlayPanel.orderOut(nil)
        logEvent("overlay", "Hidden")
        return
    }
    let width = min(area.width * 0.9, 1100)
    let height = ceil(label.cell!.cellSize(forBounds: NSRect(x: 0, y: 0, width: width, height: 150)).height)
    label.frame = NSRect(x: 8, y: 8, width: width, height: height)
    overlayPanel.setFrame(NSRect(x: area.midX - width/2 - 8, y: area.maxY - height - 16 - 12,
                          width: width + 16, height: height + 16), display: true)
    overlayPanel.orderFrontRegardless()
    logEvent("overlay", "Updated at top center, \(text.count) characters")
}

var track = [String]()
var pending = [String]()
var lookupID = UUID()
var lines = [Line]()
var request: URLSessionDataTask?
var retry = Date.distantPast
var lyricClock: LyricClock?
// Keep both timers active inside AppKit's nested menu tracking loop.
final class PlaybackTimers: NSObject {
    private var polling = false
    @objc func pollChrome(_ timer: Timer) {
        guard !polling else { return }
        polling = true
        defer { polling = false }
        tick()
    }
    @objc func advanceLine(_ timer: Timer) {
        guard timer === lineTimer else { return }
        renderLyrics()
    }
    func schedule(_ delay: Double, _ action: Selector, repeats: Bool) -> Timer {
        let timer = Timer(timeInterval: delay, target: self, selector: action, userInfo: nil, repeats: repeats)
        timer.fireDate = Date(timeIntervalSinceNow: delay)
        registerPlaybackTimer(timer)
        return timer
    }
}
let playbackTimers = PlaybackTimers()
var lineTimer: Timer?
func stopClock() {
    lineTimer?.invalidate()
    lineTimer = nil
    lyricClock = nil
    show("")
}
func renderLyrics() {
    lineTimer?.invalidate()
    lineTimer = nil
    guard let timing = lyricClock else { return }
    let now = ProcessInfo.processInfo.systemUptime
    let time = timing.lyricTime(at: now)
    let frame = lyricFrame(lines, time)
    show(frame.text)
    guard let next = frame.next, let delay = timing.delay(to: next, at: now) else { return }
    let remaining = now + delay - ProcessInfo.processInfo.systemUptime
    lineTimer = playbackTimers.schedule(max(0.001, remaining), #selector(PlaybackTimers.advanceLine(_:)), repeats: false)
}
var latestPlayback: Playback?
var chosenLyrics: Match?
var matchStatus = "Waiting for playback"
var resultCount: Int?
var lastLoaded: Playback?
func clearTrack() {
    latestPlayback = nil
    chosenLyrics = nil
    resultCount = nil
    matchStatus = "Waiting for playback"
    pending = []
    if !track.isEmpty {
        lookupID = UUID()
        request?.cancel()
        lines = []
        track = []
    }
    stopClock()
}
func load(_ song: Playback) {
    lastLoaded = song
    chosenLyrics = nil
    resultCount = nil
    matchStatus = "Searching LRCLIB…"
    lookupID = UUID()
    let token = lookupID
    request?.cancel()
    track = song.key
    lines = []
    retry = .distantFuture
    var url = URLComponents(string: "https://lrclib.net/api/search")!
    url.queryItems = [URLQueryItem(name: "q", value: song.q)]
    url.percentEncodedQuery = url.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
    var query = URLRequest(url: url.url!, timeoutInterval: 12)
    query.setValue("TinyLyrics/1.0 (macOS)", forHTTPHeaderField: "User-Agent")
    logEvent("LRCLIB", "Searching for \(song.q) (\(song.duration)s)")
    request = URLSession.shared.dataTask(with: query) { data, response, error in
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let hits = data.flatMap { try? JSONDecoder().decode([Match].self, from: $0) }
        RunLoop.main.perform(inModes: [.default, .eventTracking, .modalPanel]) {
            defer { lyricsMenu.refreshIfOpen() }
            guard token == lookupID, song.key == track, (error as? URLError)?.code != .cancelled else { return }
            guard (200..<300).contains(status), let hits = hits else {
                let reason = error?.localizedDescription ?? ((200..<300).contains(status) ? "Invalid JSON" : "Request failed")
                logEvent("LRCLIB", "HTTP \(status) • \(reason). Retrying in 30s.")
                matchStatus = "Lookup failed • retrying in 30 seconds"
                retry = Date().addingTimeInterval(30)
                return
            }
            logEvent("LRCLIB", "HTTP \(status) • \(hits.count) results")
            resultCount = hits.count
            guard let best = selectMatch(hits, for: song) else {
                matchStatus = selectionReason(hits, song)
                logEvent("match", "No synced title and artist match within 8s. Overlay hidden.")
                return
            }
            logEvent("match", "Accepted \(song.q) for video \(song.id)")
            chosenLyrics = best
            lines = parse(best.syncedLyrics ?? "")
            matchStatus = lines.isEmpty ? "No usable timestamps" : "Title and artist matched • closest duration"
            renderLyrics()
            logEvent("lyrics", lines.isEmpty ? "No usable timestamps" : "Loaded \(lines.count) lines, first at \(lines[0].time)s")
        }
    }
    request?.resume()
}

final class LyricsMenu: NSObject, NSMenuDelegate {
    let infoMenu = NSMenu(title: "Song Info")
    var infoText = ""
    private var infoOpen = false
    private var infoRows = [NSMenuItem]()
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    let status = NSMenuItem(title: "Waiting for Chrome", action: nil, keyEquivalent: "")
    let timing = NSMenu()
    var paused = false

    override init() {
        super.init()
        if let icon = NSImage(systemSymbolName: "music.note", accessibilityDescription: "Lyrics") {
            icon.isTemplate = true
            item.button?.image = icon
        } else {
            item.button?.title = "♫"
        }
        item.button?.toolTip = "Lyrics"
        menu.autoenablesItems = false
        status.isEnabled = false
        menu.addItem(status)
        let info = NSMenuItem(title: "Song Info", action: nil, keyEquivalent: "")
        infoMenu.autoenablesItems = false
        // Preserve the copy action and menu item identities while the pointer is over them.
        for index in 0..<16 {
            let entry = infoMenu.addItem(withTitle: "", action: nil, keyEquivalent: "")
            entry.isEnabled = false
            entry.isHidden = index > 0
            infoRows.append(entry)
        }
        infoMenu.addItem(.separator())
        let copy = infoMenu.addItem(withTitle: "Copy Song Info", action: #selector(copySongInfo(_:)), keyEquivalent: "")
        copy.target = self
        infoMenu.delegate = self
        info.submenu = infoMenu
        menu.addItem(info)
        menu.addItem(.separator())
        add("Pause Lyrics", #selector(togglePause(_:)))
        let game = add("Game Mode", #selector(toggleGame(_:)))
        game.state = gameMode ? .on : .off
        let lead = NSMenuItem(title: "Show Lyrics Early", action: nil, keyEquivalent: "")
        for ms in [0, 250, 500, 750, 1000] {
            let name = ms == 0 ? "On time" : "\(ms) ms"
            let choice = timing.addItem(withTitle: name, action: #selector(setLead(_:)), keyEquivalent: "")
            choice.target = self
            choice.tag = ms
            choice.state = offset == Double(ms) / 1000 ? .on : .off
        }
        lead.submenu = timing
        menu.addItem(lead)
        menu.addItem(.separator())
        add("Chrome Setup…", #selector(setupHelp(_:)))
        add("Quit Lyrics", #selector(quitLyrics(_:)), key: "q")
        item.menu = menu
    }
    @discardableResult
    func add(_ name: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let entry = menu.addItem(withTitle: name, action: action, keyEquivalent: key)
        entry.target = self
        return entry
    }
    func update(_ text: String) {
        let short = text.replacingOccurrences(of: "\n", with: " ")
        status.title = short.count > 52 ? String(short.prefix(51)) + "…" : short
        status.toolTip = text
    }
    func menuWillOpen(_ requested: NSMenu) {
        if requested === infoMenu { infoOpen = true }
    }
    func menuDidClose(_ requested: NSMenu) {
        if requested === infoMenu { infoOpen = false }
    }
    func menuNeedsUpdate(_ requested: NSMenu) {
        if requested === infoMenu { refreshInfo() }
    }
    func refreshIfOpen() {
        if infoOpen { refreshInfo() }
    }
    private func refreshInfo() {
        var rows = [String]()
        func row(_ value: String, heading: Bool = false) {
            let text = value.replacingOccurrences(of: "\n", with: " ")
            let index = rows.count
            rows.append(text)
            guard index < infoRows.count else { return }
            let entry = infoRows[index]
            if entry.isHidden { entry.isHidden = false }
            if entry.toolTip == text && (entry.attributedTitle != nil) == heading { return }
            let short = text.count > 58 ? String(text.prefix(57)) + "…" : text
            entry.toolTip = text
            entry.title = short
            entry.attributedTitle = heading ? NSAttributedString(string: short, attributes: [
                .font: NSFont.boldSystemFont(ofSize: 13), .foregroundColor: NSColor.labelColor]) : nil
        }
        if let song = latestPlayback, song.key == track, lyricClock != nil {
            let source = song.source ?? "player"
            row(source.hasPrefix("YouTube Music") ? "YouTube Music" : "YouTube", heading: true)
            row(song.title)
            row(song.artist)
            row("\(durationText(song.time)) / \(durationText(song.duration))   •   \(String(format: "%g", song.rate ?? 1))×")
            if !song.id.hasPrefix("music:") { row("Video ID   \(song.id)") }
            row("Metadata   \(source)")
            row("LRCLIB", heading: true)
            if let hit = chosenLyrics {
                row(hit.trackName ?? "Unknown title")
                row(hit.artistName ?? "Unknown artist")
                if let album = hit.albumName, !album.isEmpty { row("Album   \(album)") }
                if let id = hit.id { row("Record ID   \(id)") }
                if let length = hit.duration {
                    let delta = String(format: "%+.1f", length - song.duration)
                    row("\(durationText(length))   •   \(delta) s vs. video")
                }
                let timed = lines.filter { !$0.text.isEmpty }.count
                row("\(timed) timed lines   •   \(Int((offset * 1000).rounded())) ms early")
            }
            if let count = resultCount { row("Search results   \(count)") }
            row(matchStatus)
        } else {
            row("No active song", heading: true)
            row(pending.isEmpty ? status.title : "Waiting for the track to settle…")
        }
        infoText = rows.joined(separator: "\n")
        for entry in infoRows.dropFirst(rows.count) where !entry.isHidden { entry.isHidden = true }
    }
    @objc func copySongInfo(_ sender: NSMenuItem) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(infoText, forType: .string)
    }
    @objc func togglePause(_ sender: NSMenuItem) {
        paused.toggle()
        sender.title = paused ? "Resume Lyrics" : "Pause Lyrics"
        if paused {
            cachedTab = nil
            clearTrack()
            lastLoaded = nil
            report("Lyrics paused")
        } else {
            idleTicks = 0
            report("Looking for playback…")
            tick()
        }
    }
    @objc func toggleGame(_ sender: NSMenuItem) {
        gameMode.toggle()
        UserDefaults.standard.set(gameMode, forKey: "gameMode")
        sender.state = gameMode ? .on : .off
        overlayPanel.level = gameMode ? .screenSaver : .floating
        refreshPanel = true
        renderLyrics()
    }
    @objc func setLead(_ sender: NSMenuItem) {
        offset = Double(sender.tag) / 1000
        UserDefaults.standard.set(offset, forKey: "leadSeconds")
        for choice in timing.items { choice.state = choice === sender ? .on : .off }
        renderLyrics()
    }
    @objc func setupHelp(_ sender: NSMenuItem) {
        let alert = NSAlert()
        alert.messageText = "Connect Lyrics to Chrome"
        alert.informativeText = """
        In Chrome, enable View → Developer → Allow JavaScript from Apple Events.

        Start a song on YouTube or YouTube Music. Allow Lyrics to control Google Chrome when macOS asks. You can review this in System Settings → Privacy & Security → Automation.

        Lyrics reads tab URLs to find playback and sends title and artist searches to LRCLIB. Regular YouTube videos can also trigger a search. Pause Lyrics to stop checking Chrome.
        """
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
    @objc func quitLyrics(_ sender: NSMenuItem) {
        clearTrack()
        NSApp.terminate(nil)
    }
}
let lyricsMenu = LyricsMenu()

var lastState = ""
var nextReport = Date.distantPast
func report(_ state: String) {
    if state != lastState {
        logEvent("Chrome", state)
        lyricsMenu.update(state.contains("-1743") ? "Chrome access denied — see Chrome Setup" : state)
        lastState = state
        nextReport = .distantPast
    }
}
func tick() {
    guard !lyricsMenu.paused, let raw = readChrome() else { return }
    defer { lyricsMenu.refreshIfOpen() }
    if raw.hasPrefix("{") {
        updatePlayback(raw)
        return
    }
    pending = []
    if raw.hasPrefix("Switching music:") { clearTrack() }
    report(raw.isEmpty ? "Empty response from Chrome" : raw)
    stopClock()
}
func updatePlayback(_ raw: String) {
    do {
        let song = try JSONDecoder().decode(Playback.self, from: Data(raw.utf8))
        if song.repeatsPreviousMetadata(lastLoaded) {
            clearTrack()
            report("Switching music: previous metadata still present for \(song.id)")
            return
        }
        report("\(song.artist) — \(song.title)")
        // A playlist can update the URL, player and title on different ticks.
        if song.key != track && song.key != pending {
            logEvent("switch", "Clearing lyrics, waiting for stable metadata: \(song.id) • \(song.q)")
            clearTrack()
            pending = song.key
            return
        }
        pending = []
        if song.key != track || Date() >= retry { load(song) }
        latestPlayback = song
        let timing = LyricClock(song)
        lyricClock = timing
        renderLyrics()
        if debugEnabled && Date() >= nextReport {
            let time = timing.lyricTime(at: ProcessInfo.processInfo.systemUptime)
            let index = lines.lastIndex(where: { $0.time <= time }).map { $0 + 1 } ?? 0
            logEvent("sync", String(format: "%.1fs / %.1fs • %.2fx • line %d of %d", song.time, song.duration, timing.moving ? timing.rate : 0, index, lines.count))
            if !label.stringValue.isEmpty {
                logEvent("overlay", "Display \(overlayPanel.screen?.localizedName ?? "?"), active Space \(overlayPanel.isOnActiveSpace), visible to macOS \(overlayPanel.occlusionState.contains(.visible))")
            }
            nextReport = Date().addingTimeInterval(5)
        }
    } catch {
        cachedTab = nil
        pending = []
        report("Cannot decode playback data: \(error)")
        stopClock()
    }
}
logEvent("start", "Top center • offset \(offset)s • polling every 0.4s (1.2s idle) • Quit from the menu bar")
#if MEASURE_BRIDGE
// Report the same physical-footprint counter for each fresh process.
func footprintMiB() -> Double {
    var info = task_vm_info_data_t()
    let capacity = MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size
    var count = mach_msg_type_number_t(capacity)
    let status = withUnsafeMutablePointer(to: &info) { ptr in
        ptr.withMemoryRebound(to: integer_t.self, capacity: capacity) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
    }
    precondition(status == KERN_SUCCESS)
    return Double(info.phys_footprint) / 1048576
}
func benchmark() {
    let live = CommandLine.arguments.contains("--live")
    let loop = RunLoop.main
    show("Playback check")
    loop.run(until: Date(timeIntervalSinceNow: 0.5))
    let start = footprintMiB()
    var successes = 0
    var lastFailure = ""
    if live {
        print("Waiting for Chrome playback (60s). Check for an Automation prompt.")
        fflush(stdout)
        DispatchQueue.global().asyncAfter(deadline: .now() + 100) {
            print("Timed out after 100s while communicating with Chrome.")
            exit(3)
        }
        let deadline = Date(timeIntervalSinceNow: 60)
        var ready = false
        while Date() < deadline {
            if let raw = readChrome() {
                if raw.hasPrefix("{") { ready = true; break }
                if raw != lastFailure {
                    lastFailure = raw
                    print("Chrome status: " + String(raw.prefix(350)))
                    fflush(stdout)
                }
            }
            loop.run(until: Date(timeIntervalSinceNow: 0.4))
        }
        guard ready else {
            print("No playback detected within 60s. Check Chrome playback and Automation access.")
            exit(2)
        }
        print("Playback detected. Sampling 50 times (~20s).")
        fflush(stdout)
    } else {
        testBridge()
    }
    var samples = [Double]()
    for index in 1...(live ? 50 : 5) {
        loop.run(until: Date(timeIntervalSinceNow: 0.4))
        if live {
            autoreleasepool {
                if let raw = readChrome(), let _ = try? JSONDecoder().decode(Playback.self, from: Data(raw.utf8)) {
                    successes += 1
                }
            }
        }
        if live && index % 10 == 0 {
            print("Valid playback samples: \(successes)/\(index)")
            fflush(stdout)
        }
        if !live || index % 5 == 0 { samples.append(footprintMiB()) }
    }
    let median = samples.sorted()[samples.count / 2]
    print(String(format: "before=%.2f median=%.2f peak_sample=%.2f delta=%.2f MiB valid_samples=%d", start, median, samples.max()!, median - start, successes))
    if live && successes < 45 { exit(2) }
}
benchmark()
#else

let chromeTimer = playbackTimers.schedule(0.4, #selector(PlaybackTimers.pollChrome(_:)), repeats: true)
app.run()
#endif
