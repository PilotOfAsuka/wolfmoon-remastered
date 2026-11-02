class_name WolfClassicWorld
extends WolfRemasteredWorld
## Original raster and effects, cropped above the phone HUD. Shared UI stays outside.
var raster: ImageTexture
var raster_id: int=0
var raster_revision: int=-1
var overlay_revision: int=-1
var raster_size: Vector2=Vector2.ZERO

func synchronize(state: Dictionary,delta: float) -> void:
	if not state.get("world_ready",false) or not state.has("classic_background") or size.y<=0:return
	if state.get("full_map",false):
		super.synchronize(state,delta)
		raster_size=Vector2.ZERO
		return
	var image: Image=state.classic_background
	var changed: bool=raster_id!=image.get_instance_id()
	if changed:
		raster=ImageTexture.create_from_image(image);raster_id=image.get_instance_id();raster_revision=-1
	if raster_revision!=int(state.render_revision):
		raster.update(image);raster_revision=int(state.render_revision)
	pixel_scale=minf(size.x/240.0,size.y/281.0);projection=Vector2.ONE*pixel_scale
	var origin: Vector2=(size-Vector2(240,281)*pixel_scale)*0.5
	if changed or raster_size!=size:
		base_layer.plan=[{"kind":"texture","texture":raster,"rect":Rect2(Vector2.ZERO,Vector2(240,281)*pixel_scale),"source":Rect2(0,0,240,281)}]
		base_layer.queue_redraw();overlay_revision=-1;raster_size=size
	base_layer.position=origin;overlay_layer.position=origin;base_layer.material=null
	if overlay_revision!=int(state.get("overlay_revision",-1)):
		var commands: Array=[]
		for command: Dictionary in state.get("overlay_commands",[]):
			if command.get("phase","")=="weather":
				var copy: Dictionary=command.duplicate();copy.phase="classic_weather";commands.append(copy)
			else:commands.append(command)
		overlay_layer.plan=prepare(commands,true);overlay_layer.queue_redraw();overlay_revision=int(state.get("overlay_revision",-1))
	base_layer.show();overlay_layer.show();sky_layer.hide();cloud_layer.hide();rain_layer.hide();map_layer.hide()
