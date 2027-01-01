extends RefCounted
## Load once per process. Other platforms and packages without the optional
## Windows binary use the same local-space interpolation in GDScript.
const CLASS := &"SFLocalPoses"
const PATH := "res://native/pose.gdextension"
const BINARY := "res://native/pose_win64.dll"
static var checked:=false
static var active:=false

static func available() -> bool:
	if checked:return active
	checked=true
	if "--pose-script" in OS.get_cmdline_user_args():return false
	if not OS.has_feature("windows") or not OS.has_feature("x86_64") or OS.has_feature("double"):return false
	if not ClassDB.class_exists(CLASS):
		if not FileAccess.file_exists(PATH) or not FileAccess.file_exists(BINARY):return false
		if GDExtensionManager.load_extension(PATH)!=GDExtensionManager.LOAD_STATUS_OK:return false
	if not ClassDB.class_exists(CLASS):return false
	var a:Array[Transform3D]=[Transform3D.IDENTITY,Transform3D(Basis.IDENTITY,Vector3.UP)]
	var b:Array[Transform3D]=[Transform3D(Basis(Vector3.UP,1.),Vector3.RIGHT),Transform3D(Basis(Vector3.UP,1.),Vector3(1.,2.,0.))]
	var result:Array[Transform3D]=[]
	result.resize(2)
	var ok:bool=ClassDB.class_call_static(CLASS,&"mix",a,b,result,PackedInt32Array([-1,0]),PackedByteArray([0,1]),PackedByteArray([0,0]),Vector3(.5,.75,.5))
	active=ok and result[1].is_equal_approx(Transform3D(Basis(Vector3.UP,.5),Vector3(.5,1.75,0.)))
	if not active:push_warning("Pose validation failed, using script interpolation.")
	return active

static func topology(parents:Array[int]) -> PackedInt32Array:
	# The runtime skeleton uses parent 0 for bone 0. Match the GDScript
	# hierarchy rule, where only a lower index is an actual parent.
	var result:=PackedInt32Array(parents)
	for i in result.size():
		if parents[i]<0 or parents[i]>=i:result[i]=-1
	return result
