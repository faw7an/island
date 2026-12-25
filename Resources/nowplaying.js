// Runs inside /usr/bin/osascript, because macOS only shares now-playing data with Apple's own programs.
//   osascript -l JavaScript nowplaying.js stream          one JSON object per line, on change;
//                                                         takes the commands below as lines on stdin
//   osascript -l JavaScript nowplaying.js send toggle|next|previous
//   osascript -l JavaScript nowplaying.js seek <seconds>
ObjC.import('Foundation')

const FRAMEWORK = '/System/Library/PrivateFrameworks/MediaRemote.framework'
const SEND = { toggle: 2, next: 4, previous: 5 }
const REPORTED = { 2: 'toggle', 4: 'next', 5: 'previous', 45: 'seek' }
const INFO = 'kMRMediaRemoteNowPlayingInfo'

function attempt(read, fallback) {
  try {
    const value = read()
    return value === undefined ? fallback : value
  } catch (error) {
    return fallback
  }
}

let heldPause = {}

function infoOf(Request) {
  const item = Request.localNowPlayingItem
  if (item.isNil()) return null
  const info = item.nowPlayingInfo
  return info.isNil() ? null : info
}

function snapshot(Request, info, playing) {
  const field = (name) => attempt(() => ObjC.unwrap(info.objectForKey(INFO + name)), null)
  const text = (name) => {
    const value = field(name)
    return typeof value === 'string' ? value : ''
  }
  const number = (name) => {
    const value = field(name)
    return typeof value === 'number' && isFinite(value) ? value : null
  }

  const song = {
    title: text('Title'),
    artist: text('Artist'),
    album: text('Album'),
    duration: number('Duration'),
    elapsed: number('ElapsedTime') || 0,
    timestamp: attempt(() => {
      const date = info.objectForKey(INFO + 'Timestamp')
      return date.isNil() ? null : date.timeIntervalSince1970
    }, null),
    rate: number('PlaybackRate') || 0,
    commands: attempt(() => {
      const list = Request.localSupportedCommands
      if (list.isNil()) return null
      const names = []
      for (let i = 0; i < list.count; i++) {
        const entry = list.objectAtIndex(i)
        const name = REPORTED[entry.command]
        if (name && entry.isEnabled) names.push(name)
      }
      return names.sort()
    }, null),
  }
  if (!song.title && !song.artist) return null
  const client = attempt(() => Request.localNowPlayingPlayerPath.client, null)
  song.bundleID = attempt(() => ObjC.unwrap(client.bundleIdentifier), null)
  song.pid = attempt(() => client.processIdentifier, null)
  song.trackID = [song.bundleID, song.title, song.artist, song.album].join('\u001f')
  // Some players keep a non-zero rate while paused; the play state is the better witness.
  // Work out where the pause happened once, then hold it until the player reports something new.
  if (playing === false && song.rate !== 0) {
    const key = [song.trackID, song.elapsed, song.timestamp].join('\u001f')
    if (heldPause.key !== key) {
      const now = Date.now() / 1000
      const moved = song.timestamp ? (now - song.timestamp) * song.rate : 0
      heldPause = { key, elapsed: song.elapsed + moved, timestamp: now }
    }
    song.elapsed = heldPause.elapsed
    song.timestamp = heldPause.timestamp
    song.rate = 0
  } else {
    heldPause = {}
  }
  return song
}

function artworkOf(Request) {
  const present = (data) => (data && !data.isNil() && Number(data.length) > 0 ? data : null)
  const item = Request.localNowPlayingItem
  return attempt(() => present(item.nowPlayingInfo.objectForKey(INFO + 'ArtworkData')), null)
    || attempt(() => present(item.artwork.imageData), null)
}

// Returns an error message, or null when the command was sent.
function perform(verb, value) {
  if (verb === 'send' && value in SEND) {
    return $.MRMediaRemoteSendCommand(SEND[value], $()) ? null : 'The player refused the command'
  }
  if (verb === 'seek' && isFinite(parseFloat(value))) {
    $.MRMediaRemoteSetElapsedTime(parseFloat(value))
    return null
  }
  return 'usage: stream | send toggle|next|previous | seek <seconds>'
}

// Calls back for every line on stdin as soon as it arrives, and with null when stdin closes.
function listen(onLine) {
  const input = $.NSFileHandle.fileHandleWithStandardInput
  let rest = ''
  ObjC.registerSubclass({
    name: 'IslandCommandListener',
    methods: {
      'ready:': {
        types: ['void', ['id']],
        implementation: () => {
          const data = input.availableData
          if (Number(data.length) === 0) return onLine(null) // the bridge hands large integers over as strings
          rest += ObjC.unwrap($.NSString.alloc.initWithDataEncoding(data, $.NSUTF8StringEncoding)) || ''
          const lines = rest.split('\n')
          rest = lines.pop()
          lines.forEach(onLine)
          input.waitForDataInBackgroundAndNotify
        },
      },
    },
  })
  const listener = $.IslandCommandListener.alloc.init
  $.NSNotificationCenter.defaultCenter.addObserverSelectorNameObject(
    listener, 'ready:', $.NSFileHandleDataAvailableNotification, input)
  input.waitForDataInBackgroundAndNotify
  return listener
}

function stream(Request) {
  const out = $.NSFileHandle.fileHandleWithStandardOutput
  const print = (text) => out.writeData($(text + '\n').dataUsingEncoding($.NSUTF8StringEncoding))
  let open = true
  let eagerUntil = 0
  const listener = listen((line) => {
    if (line === null) {
      open = false
      return
    }
    const [verb, value] = line.split(' ')
    perform(verb, value)
    eagerUntil = Date.now() + 3000
  })
  let lastText = null
  let lastTrack = null
  let lastArtwork = null
  let song = null
  let lastInfo = null
  let lastPlaying = null
  let changedAt = 0
  let lookedAt = 0
  while (open) {
    // Reading every detail is the costly part, so while nothing changes only ask whether anything did.
    // Covers and allowed buttons can arrive by themselves: look closely for 5 s after a change, then every 3 s.
    const now = Date.now()
    const info = attempt(() => infoOf(Request), null)
    const playing = attempt(() => Request.localIsPlaying, true)
    const same = playing === lastPlaying
      && (info && lastInfo ? attempt(() => info.isEqualToDictionary(lastInfo), false) : info === lastInfo)
    if (!same) changedAt = now
    lastInfo = info
    lastPlaying = playing
    if (!same || now - lookedAt > (now - changedAt < 5000 ? 0 : 3000)) {
      lookedAt = now
      song = info && attempt(() => snapshot(Request, info, playing), null)
      report(song)
    }
    // Watch closely right after a button press; a command also ends the wait early.
    const pause = Date.now() < eagerUntil ? 0.08 : song && song.rate > 0 ? 0.5 : 0.9
    $.NSRunLoop.currentRunLoop.runModeBeforeDate($.NSDefaultRunLoopMode, $.NSDate.dateWithTimeIntervalSinceNow(pause))
  }

  function report(song) {
    const text = JSON.stringify(song || {})
    if (song) {
      // Players may update the title before the cover, so keep checking for a different one.
      const data = artworkOf(Request)
      const artwork = data ? data.length + ':' + data.hash : null
      const fresh = artwork && (artwork !== lastArtwork || song.trackID !== lastTrack)
      lastTrack = song.trackID
      lastArtwork = artwork
      if (fresh) print(JSON.stringify({ ...song, artwork: ObjC.unwrap(data.base64EncodedStringWithOptions(0)) }))
      else if (text !== lastText) print(text)
    } else {
      lastTrack = lastArtwork = null
      if (text !== lastText) print('{}')
    }
    lastText = text
  }
}

function run(argv) {
  if (!$.NSBundle.bundleWithPath(FRAMEWORK).load) throw new Error('MediaRemote is unavailable')
  ObjC.bindFunction('MRMediaRemoteSendCommand', ['bool', ['int', 'id']])
  ObjC.bindFunction('MRMediaRemoteSetElapsedTime', ['void', ['double']])
  if (argv[0] === 'stream') return stream($.NSClassFromString('MRNowPlayingRequest'))
  const failure = perform(argv[0], argv[1])
  if (failure) throw new Error(failure)
  $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.1))
}
