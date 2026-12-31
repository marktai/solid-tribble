extends RefCounted

const POSITIONS=[KEY_W,KEY_A,KEY_S,KEY_D,KEY_F,KEY_Q]
const MODES=['Auto','Colemak','QWERTY']
var letters='WASDFQ'
var mode=0
var config=ConfigFile.new()
var check_after=0

func _init():
	if config.load('user://controls.cfg')==OK:
		mode=clampi(int(config.get_value('controls','labels',0)),0,MODES.size()-1)
	if OS.has_feature('web'):
		JavaScriptBridge.eval("""(()=>{
			const kb=navigator.keyboard;
			if(!kb?.getLayoutMap)return;
			const update=()=>kb.getLayoutMap().then(map=>{
				window.emberKeys=['KeyW','KeyA','KeyS','KeyD','KeyF','KeyQ'].map(code=>map.get(code)||code[3]).join('').toUpperCase();
			}).catch(()=>{});
			kb.addEventListener('layoutchange',update);
			window.addEventListener('focus',update);
			update();
		})()""")

func cycle():
	mode=(mode+1)%MODES.size()
	config.set_value('controls','labels',mode)
	config.save('user://controls.cfg')

func current():
	if mode==1: return 'WARSTQ'
	if mode==2: return 'WASDFQ'
	if Time.get_ticks_msec()>=check_after:
		check_after=Time.get_ticks_msec()+1000
		var layout=''
		if OS.has_feature('web'):
			layout=JavaScriptBridge.eval("window.emberKeys || ''")
		else:
			for key in POSITIONS: layout+=OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(key))
		if layout.length()==6: letters=layout.to_upper()
	return letters

func observe(input):
	var index=POSITIONS.find(input.physical_keycode)
	if index<0 or input.unicode<33 or input.ctrl_pressed or input.meta_pressed or input.alt_pressed: return
	var label=String.chr(input.unicode).to_upper()
	if label.length()==1: letters[index]=label
