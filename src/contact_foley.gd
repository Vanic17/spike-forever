extends RefCounted
## Short original, non-musical impact transients. Built once on loading, never
## during a rally. No dependencies on imported streams or the gameplay RNG.
const RATE:=24000
static var cached:Dictionary={}

static func banks() -> Dictionary:
	if cached.is_empty():
		for kind in ["shank","fingers","tape","mesh"]:
			var streams:Array[AudioStreamWAV]=[]
			for variant in 3:streams.append(make_hit(kind,variant))
			cached[kind]=streams
	return cached

static func make_hit(kind:String, variant:int) -> AudioStreamWAV:
	var random:=RandomNumberGenerator.new()
	random.seed=24021+variant
	var count:=int(RATE*(.245 if kind in ["tape","mesh"] else .14))
	var data:=PackedByteArray()
	data.resize(count*2)
	var low:=0.
	var slow:=0.
	var pitch:=1.+.045*(variant-1)
	for i in count:
		var t:=float(i)/RATE
		var white:=random.randf_range(-1.,1.)
		low+=.47*(white-low)
		slow+=.16*(low-slow)
		var snap:=white-low
		var pressure:=sin(TAU*t*pitch*(158.+40.*exp(-t*95.)))
		var value:=0.
		match kind:
			"shank":
				# Slap, then a short scraping sound leaving one forearm.
				value=(.56*pressure+.34*low)*exp(-t*37.)+.73*snap*exp(-absf(t-.011)*98.)
			"fingers":
				var second:=maxf(t-.014,0.)
				value=.83*snap*exp(-t*180.)+.32*pressure*exp(-t*82.)
				if second>0.:value+=(.46*low+.23*snap)*exp(-second*134.)
			"tape":
				var rattle:=exp(-absf(t-.034)*121.)+.51*exp(-absf(t-.076)*105.)
				value=(.78*low+.36*pressure)*exp(-t*48.)+(.68*low+.32*snap)*rattle
				value+=sin(TAU*t*pitch*(89.-t*54.))*.28*exp(-t*14.)
			"mesh":
				value=(slow*1.14+.24*pressure)*exp(-t*17.)+.23*low*exp(-absf(t-.043)*54.)
		value*=smoothstep(0.,.0004,t)*(1.-smoothstep(.72,1.,float(i)/count))
		data.encode_s16(i*2,roundi(clampf(value,-.96,.96)*32767.))
	var clip:=AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=RATE
	clip.stereo=false
	clip.data=data
	return clip
