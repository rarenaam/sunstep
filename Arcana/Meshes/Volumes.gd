extends RefCounted
## Nested shells and flame tongues share one indexed draw. UV.y runs from base to tip.
const STYLES=["orb","flame","beam","column","mist","cloud","smoke","hole","blast","tear"]
var vertices=PackedVector3Array()
var normals=PackedVector3Array()
var coords=PackedVector2Array()
var colors=PackedColorArray()
var triangles=PackedInt32Array()

func make(style:String,level:int)->ArrayMesh:
	var flame=style=="flame"
	var beam=style in ["beam","column"]
	var vapor=style in ["cloud","mist","smoke"]
	var slit=style=="tear"
	var layers=1
	if flame: layers=[3,5,7,10][level]
	elif style in ["orb","blast"] or beam: layers=1 if level<1 else (3 if level==3 else 2)
	elif vapor: layers=1 if level<2 else 2
	var sides=[10,16,24,34][level]
	var rows=[7,11,16,23][level]
	if vapor or flame or beam: sides=[7,9,13,17][level]
	if slit: rows*=2
	for shell in layers:
		var offset=vertices.size()
		var angle=shell*2.39996
		for i in rows+1:
			var f=i/float(rows)
			var theta=PI*(f-.5)
			var radius=cos(theta)
			var y=sin(theta)
			var center=Vector3.ZERO
			if flame:
				y=(f*1.95-.89) if shell==0 else f*(1.08+.35*sin(angle*7.))-.86
				var spread=(.16+.26*pow(1.-f,1.3)) if shell>0 else 0.
				center=Vector3(cos(angle+f*2.8),0,sin(angle+f*2.8))*spread
				radius=(.5 if shell==0 else .19)*pow(1.-f,.71)*smoothstep(0.,.17,f)
			elif beam:
				y=f*2.-1.
				radius=[.18,.56,.95][shell]*(.89+.09*cos(f*21.+angle))
			elif slit:
				center.x=.085*sin(17.*f)+.04*sin(39.*f)
				radius*=.195
				y*=.83
			else:
				var scale_factor=.356 if style=="hole" else ([.57,.412,.686][shell] if not vapor else [1.,.693][shell])
				radius*=scale_factor
				y*=scale_factor
			for j in sides+1:
				var u=j/float(sides)
				var radial=Vector3(cos(u*TAU),0,sin(u*TAU))
				var p=center+radial*maxf(radius,.0003)+Vector3.UP*y
				if slit: p.z*=.54
				vertices.append(p)
				normals.append(radial if flame or beam else (radial*cos(theta)+Vector3.UP*sin(theta)).normalized())
				coords.append(Vector2(u,f))
				colors.append(Color(shell/12.,.5+.49*cos(angle),.5+.49*sin(angle)))
				if j*i>0:
					var v=vertices.size()-1
					triangles.append_array([v-sides-2,v-sides-1,v,v-sides-2,v,v-1])
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=vertices
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_COLOR]=colors
	a[Mesh.ARRAY_TEX_UV]=coords
	a[Mesh.ARRAY_INDEX]=triangles
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return mesh
