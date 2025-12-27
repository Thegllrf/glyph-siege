"""Mends the sound of Godot's index.js for the browser version, for tools/web.py. Made for 4.5.2; the build stops when
a place has changed.

There a looped sound begins again from the place where it was first started, not from its beginning. Our loops are
started just before their end, behind the opening stroke, so only that last piece was repeated, up to 70 times a second.
And every start copied the whole decoded sound twice: hundreds of MB of garbage in a second.
"""

MENDS = [
    # One buffer may sound in many places at once.
    ("getAudioBuffer(){return this._duplicateAudioBuffer()}", "getAudioBuffer(){return this._audioBuffer}"),
    # The browser loops without a gap, and then never says "ended".
    ("_addEndedListener(){if(", '_addEndedListener(){this._source.loop=this.getSample().loopMode==="forward";if('),
    # What an earlier source says late does not start the sound anew.
    ("this._onended=_=>{if(self.isPaused){return}", "this._onended=event=>{if(self.isPaused||event.target!==self._source){return}"),
    # The place in the sound, which now goes on counting behind its end.
    ("/this.getSample().sampleRate+this.offset;break;",
     "/this.getSample().sampleRate+this.offset;if(this._source?.loop)this._playbackPosition%=this._source.buffer.duration;break;"),
    # After a pause both the sound and the count go on where they were.
    ("_unpause(){this._restart();this.isPaused=false;this.pauseTime=0}",
     "_unpause(){if(!this.isPaused)return;this.offset+=this.pauseTime;if(this.getSample().loopMode===\"forward\")this.offset%=this.getSample()._audioBuffer.duration;"
     "this.pauseTime=0;this._resetSourceStartTime();this._restart();this.isPaused=false}"),
]


def mend(script: str) -> str:
    for old, new in MENDS:
        if script.count(old) != 1:
            raise SystemExit(f"index.js: found {script.count(old)} times instead of once, see tools/web_engine.py: {old}")
        script = script.replace(old, new)
    return script
