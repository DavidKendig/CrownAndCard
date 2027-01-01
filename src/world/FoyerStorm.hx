// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.FoyerArt;
import render.BuildShader;
import render.IndexCanvas;
import render.MeshBuilder;
import render.Palette;
import render.SkyShader;
import h3d.col.Point;
import h3d.prim.UV;
import world.Lightning.StormClock;
import world.Lightning.Strike;
import world.Lightning.StrikeKind;
import world.StormLight.StormOpening;

/** Palette-rendered courtyard, leaded clear glass and an independent cosmetic storm. */
class FoyerStorm {
	final exterior:Array<BuildShader> = [];
	final rain:Array<BuildShader> = [];

	/** The rain outside the windows and glass walls, which someone on the drive walks through. **/
	final beside:Array<BuildShader> = [];
	final trees:Array<render.BuildSprite> = [];
	final fx = new rng.Xoshiro128ss(781, 2917, 513, 9001);
	final settings:core.Settings;
	final map:GridMap;
	var elapsed = 0.0;

	/** Lightning, as every surface sees it. **/
	final light = new render.BuildShader.StormUniforms();

	/** The farthest any part of the sky is from anywhere on the map. **/
	public final skyDistance:Float;
	final openings:Array<StormOpening>;
	final clock:StormClock;
	final sky:SkyShader;
	final bolts:Array<h3d.mat.Texture>;
	final crawlers:Array<h3d.mat.Texture>;
	var strike:Null<Strike>;
	var strikeAge = 0.0;

	/** Drops catch light from every side, so rain shines even with the lightning behind it. **/
	static inline var WET = 2.6;
	var frozen:Null<Float>;

	final audio:StormAudio;
	final mix = new StormMix();
	public final frames:Array<BuildShader> = [];

	/** `center` is the middle of the courtyard before the south front. With a `drive`, that's where the drive is, and the railings and the woods stand beyond it. **/
	public function new(map:GridMap, center:Float, textures:art.WorldTextures, lut:h3d.mat.Texture,
		parent:h3d.scene.Object, settings:core.Settings, palette:Palette, ?drive:FrontDrive) {
		this.map = map;
		this.settings = settings;
		openings = StormLight.openings(map);
		shareOpenings();
		// Weather has a generator of its own, so drawing it differently never moves the trees.
		var weather = new rng.Xoshiro128ss(4099, 77, 31337, 1789);
		clock = new StormClock(weather);
		audio = new StormAudio(weather);
		var drawn = new art.LightningArt(weather);
		bolts = [for (_ in 0...6) drawn.bolt(false)];
		crawlers = [for (_ in 0...2) drawn.bolt(true)];
		hxd.Window.getInstance().addEventTarget(onWindowEvent);
		// The grounds reach farther where windows look out past the courtyard.
		var west=center-75, courtWest=center-42, courtEast=center+42, westward=false;
		for(w in HouseWindows.glazed(map)) {
			if(w.axis==1) {
				courtWest=Math.min(courtWest,w.a0-14);
				courtEast=Math.max(courtEast,w.a1+14);
			} else if(w.inward>0) westward=true;
		}
		if(westward) courtWest=Math.min(courtWest,-15);
		west=Math.min(west,courtWest-45);
		var east=Math.max(center+75,courtEast+45);
		// The railings along the front, and how much farther out than without a drive everything beyond them is.
		var court=drive==null ? null : drive.grounds, front=court==null ? -15. : court.y0-.1, farther=-15-front;
		var across=1+Math.max(east,map.width-west),along=map.height+126.+farther;
		skyDistance=Math.sqrt(across*across+along*along+70*70);
		function mesh(b:MeshBuilder, tex:h3d.mat.Texture, ?alpha:Float=1, cutout:Bool=false):h3d.scene.Mesh {
			var mat = h3d.mat.Material.create();
			mat.mainPass.enableLights = false; mat.shadows = false; mat.mainPass.culling = None;
			var sh = new BuildShader(tex,lut,cutout); sh.opacity = alpha;
			if (alpha < 1) { mat.blendMode = Alpha; mat.mainPass.depthWrite = false; }
			mat.mainPass.addShader(sh);
			return new h3d.scene.Mesh(b.toPrimitive(),mat,parent);
		}
		function finish(b:MeshBuilder, tex:h3d.mat.Texture, outside:Bool, cutout:Bool=false):BuildShader {
			var m=mesh(b,tex,1,cutout), sh=m.material.mainPass.getShader(BuildShader);
			if(outside) { sh.visibility=.12; exterior.push(sh); sh.shareStorm(light,1); } else frames.push(sh);
			return sh;
		}
		// Maps with baked light use the painted surfaces, each at its own scale.
		var painted=textures.refined, spans=new Map<MeshBuilder,Array<Float>>();
		function box(b:MeshBuilder,x0:Float,y0:Float,z0:Float,x1:Float,y1:Float,z1:Float,shade:Float=4):Void {
			var s=spans.get(b);
			if(s==null) MeshBuilder.box(b,b,x0,y0,z0,x1,y1,z1,shade);
			else MeshBuilder.litBox(b,b,x0,y0,z0,x1,y1,z1,shade,s[0],s[1],s[0],s[1],s[2]==1,s[2]==1);
		}
		var stone=new MeshBuilder(), brass=new MeshBuilder(), wood=new MeshBuilder(), glass=new MeshBuilder();
		if(painted) {
			spans.set(stone,textures.span("ivory"));
			spans.set(wood,textures.span("tableWood").concat([1]));
		}
		function rod(x0:Float,y0:Float,z0:Float,x1:Float,y1:Float,z1:Float):Void
			if(painted) MeshBuilder.bar(brass,x0,y0,z0,x1,y1,z1,4,textures.span("brassBar")[0]) else box(brass,x0,y0,z0,x1,y1,z1);
		for(w in map.windows) {
			// Measured along the wall, out from it into the room, and up.
			function place(a:Float,out:Float,z:Float):Point
				return w.axis==1 ? new Point(a,w.at+out*w.inward,z) : new Point(w.at+out*w.inward,a,z);
			function part(b:Null<MeshBuilder>,a0:Float,out0:Float,z0:Float,a1:Float,out1:Float,z1:Float):Void {
				var p=place(a0,out0,z0), q=place(a1,out1,z1);
				var x0=Math.min(p.x,q.x), y0=Math.min(p.y,q.y), x1=Math.max(p.x,q.x), y1=Math.max(p.y,q.y);
				if(b==null) rod(x0,y0,z0,x1,y1,z1) else box(b,x0,y0,z0,x1,y1,z1);
			}
			// Deep marble reveals and projecting sill, with brass and mahogany inner moldings.
			for(a in [w.a0,w.a1]) {
				part(stone,a-.16,-Math.max(.2,w.depth+.03),w.bottom-.2,a+.16,.23,w.top+.2);
				part(wood,a-.075,.24,w.bottom,a+.075,.32,w.top);
			}
			for(z in [w.bottom,w.top]) {
				part(stone,w.a0-.24,-Math.max(.25,w.depth+.08),z-.13,w.a1+.24,.4,z+.13);
				part(null,w.a0,.25,z-.035,w.a1,.34,z+.035);
			}
			// Stepped cornice and raised fillets catch the foyer's warm light.
			part(stone,w.a0-.3,-.1,w.top+.2,w.a1+.3,.48,w.top+.34);
			for(a in [w.a0-.12,w.a1+.12]) part(null,a-.018,.235,w.bottom+.16,a+.018,.27,w.top-.16);
			var mid=(w.a0+w.a1)/2;
			part(null,mid-.045,.13,w.bottom,mid+.045,.23,w.top);
			for(up in [1.5,3.1]) part(null,w.a0,.13,w.bottom+up-.045,w.a1,.23,w.bottom+up+.045);
			// Diamond leadwork in the transom echoes the manor's geometric brass inlay.
			var inset=painted ? .56 : .5, half=painted ? .37 : .44, along=painted ? .7/textures.span("brassBar")[0]:0;
			for(a in [w.a0+inset,w.a1-inset]) {
				var corners=[place(a-half,.18,w.bottom+3.75),place(a,.18,w.bottom+4.4),place(a+half,.18,w.bottom+3.75),place(a,.18,w.bottom+3.15)];
				for(i in 0...4) line(brass,corners[i],corners[(i+1)%4],.025,along);
			}
			var facing=w.axis==1 ? new Point(0,1,0) : new Point(1,0,0);
			glass.quad(place(w.a0,.08,w.top),place(w.a1,.08,w.top),place(w.a1,.08,w.bottom),place(w.a0,.08,w.bottom),
				new UV(0,0),new UV(1,0),new UV(1,1),new UV(0,1),facing,0);
		}
		// A picture brings its own frame and leads, and stands in front of its pane.
		for(w in map.curtained) {
			var at=w.at-.03*w.inward;
			function corner(a:Float,z:Float):Point return w.axis==1 ? new Point(a,at,z) : new Point(at,a,z);
			glass.quad(corner(w.a0,w.top),corner(w.a1,w.top),corner(w.a1,w.bottom),corner(w.a0,w.bottom),
				new UV(0,0),new UV(1,0),new UV(1,1),new UV(0,1),w.axis==1 ? new Point(0,1,0) : new Point(1,0,0),0);
		}
		finish(stone,textures.get("ivory"),false);
		finish(brass,textures.get(painted?"brassBar":"brass"),false);
		finish(wood,textures.get("tableWood"),false);
		var glassMesh=mesh(glass,FoyerArt.material(Palette.NAVY,9).toIndexTexture(false,true),.075);
		glassMesh.material.mainPass.getShader(BuildShader).visibility=0;

		function texture(name:String):h3d.mat.Texture
			return painted ? textures.get(name) : FoyerArt.texture(false,true,"materials/courtyard-"+name+".png",palette,256,256);
		var ground=new MeshBuilder(), fence=new MeshBuilder(), earth=painted?textures.span("gravel"):[1.,1.];
		if(painted) {
			spans.set(ground,earth);
			spans.set(fence,textures.span("iron"));
		}
		layGround(ground,(x0,y0,x1,y1)->box(ground,x0,y0,-.3,x1,y1,GROUND,9),earth[0],earth[1],west,-70-farther,east,map.height+45);
		finish(ground,texture("gravel"),true);
		// Wet slate paths and low hedges have real depth and parallax through every pane.
		var path=new MeshBuilder(), hedge=new MeshBuilder(), puddles=new MeshBuilder(), planted:Array<Float>=[];
		if(painted) {
			spans.set(path,textures.span("slate"));
			spans.set(hedge,textures.span("hedge"));
		}
		// Painted puddles lie flat on the slate, each turned and sized a little differently.
		function puddle(x:Float,y:Float,i:Int):Void {
			var w=(i%2==0 ? .45 : -.45)*(1-i%3*.12), h=(i%4<2 ? .675 : -.675)*(1-i%3*.12);
			puddles.quad(new Point(x-w,y+h,-.03),new Point(x+w,y+h,-.03),new Point(x+w,y-h,-.03),new Point(x-w,y-h,-.03),
				new UV(0,0),new UV(1,0),new UV(1,1),new UV(0,1),new Point(0,0,1),4);
		}
		var walkWest=Math.min(center-45,courtWest+6), walkEast=Math.max(center+45,courtEast-6);
		if(court==null) {
			box(path,center-2,-60,-.075,center+2,.8,-.045,5);
			box(path,walkWest,-9,-.075,walkEast,-6,-.045,5);
		} else {
			// The walk along the house stops at the drive's hedges, and lawns take the place of the gravel.
			var lawn=new MeshBuilder(), wide=textures.span("lawn");
			spans.set(lawn,wide);
			for(part in [[walkWest,court.x0-1.4],[court.x1+1.4,walkEast]]) if(part[1]>part[0]) box(path,part[0],-9,-.075,part[1],-6,-.03,5);
			for(part in [[courtWest,court.x0-1.],[court.x1+1.,courtEast]]) if(part[1]>part[0]) box(lawn,part[0],front,-.2,part[1],-1.,-.05,9);
			finish(lawn,textures.get("lawn"),true);
		}
		/** Whether something at `x` would stand in the drive. **/
		function inCourt(x:Float,reach:Float):Bool return court!=null && x>court.x0-reach && x<court.x1+reach;
		for(side in [-1,1]) if(court==null) {
			var x=center+side*8;
			box(hedge,x-3,-6,.0,x+3,-3,.85,8);
			if(painted) for(i in 0...3) puddle(x-1.8+i*1.7,-7.3-i%2*.5,i+(side>0 ? 2 : 0));
			else for(i in 0...8) box(puddles,x-2+i*.6,-7.9,-.04,x-1.7+i*.6,-6.4,-.025,4);
		}
		// The same hedges run on along the front, wherever windows look past the courtyard.
		for(w in HouseWindows.glazed(map)) if(w.axis==1 && w.inward>0) {
			var side=w.a0<center ? -1 : 1;
			for(i in 1...20) {
				var x=center+side*(8+i*9);
				if(x-3>w.a1+3 || x+3<w.a0-3 || planted.indexOf(x)>=0 || inCourt(x,4.6)) continue;
				planted.push(x);
				box(hedge,x-3,-6,0,x+3,-3,.85,8);
				if(painted) puddle(x+side*1.4,-7.4-i%2*.5,i);
			}
		}
		if(westward) {
			// And round the corner: a walk, hedges and puddles down the west side.
			box(path,-9,-6,-.075,-6,map.height+20,-.045,5);
			for(i in 0...Std.int((map.height+18)/9)) {
				var y=i*9+3.;
				box(hedge,-6,y-3,0,-3,y+3,.85,8);
				if(painted) puddle(-7.6+i%2*.4,y+1.6,i);
			}
		}
		// Windows anywhere but along the south and west edges get a walk and hedges of their own, where there's open ground.
		var others=new Map<String,{axis:Int,at:Int,inward:Int,a0:Int,a1:Int}>();
		for(w in HouseWindows.glazed(map)) if(w.inward<0 || w.at!=1) {
			var key=w.axis+":"+w.at+":"+w.inward, r=others.get(key), a0=Math.floor(w.a0), a1=Math.ceil(w.a1);
			if(r==null) others.set(key,{axis:w.axis,at:w.at,inward:w.inward,a0:a0,a1:a1});
			else { r.a0=a0<r.a0 ? a0 : r.a0; r.a1=a1>r.a1 ? a1 : r.a1; }
		}
		// Rooms open to the grounds look out over a garden of their own.
		var gardens=[for(room in StormLight.openRooms(map)) if(onFirstStorey(room)) room];
		var walls=[for(r in others) r];
		walls.sort((a,b)->a.axis!=b.axis ? a.axis-b.axis : a.at!=b.at ? a.at-b.at : a.inward-b.inward);
		for(r in walls) {
			function strip(b:MeshBuilder,from:Int,to:Int,z0:Float,z1:Float,shade:Float,run:Int,gap:Int):Void {
				// Out from the wall's outer face, a meter at a time, so it stops short of other wings and of the gardens.
				for(a in r.a0-10...r.a1+10) {
					if((a-r.a0+10)%(run+gap)>=run) continue;
					var p=r.at-r.inward*(1+from), q=r.at-r.inward*(1+to), lo=p<q ? p : q;
					var clear=true;
					for(c in lo...lo+to-from) {
						var x=r.axis==0 ? c : a, y=r.axis==0 ? a : c;
						if(!openGround(x,y) || map.outside(x,y) || Lambda.exists(gardens,g->x>g.x0-8 && x<g.x1+7 && y>=g.y0 && y<g.y1+24)) clear=false;
					}
					if(!clear) continue;
					if(r.axis==0) box(b,lo,a,z0,lo+to-from,a+1,z1,shade) else box(b,a,lo,z0,a+1,lo+to-from,z1,shade);
				}
			}
			strip(hedge,3,5,0,.85,8,6,3);
			strip(path,6,8,-.075,-.045,5,1,0);
		}
		for(g in gardens) {
			var mid=(g.x0+g.x1)/2;
			box(path,mid-2,g.y1,-.075,mid+2,g.y1+22,-.045,5);
			box(path,mid-26,g.y1+9,-.075,mid+26,g.y1+12,-.045,5);
			for(side in [-1,1]) {
				for(i in 0...3) {
					var x=mid+side*(6+i*7.5);
					box(hedge,x-2.8,g.y1+5.5,0,x+2.8,g.y1+7,.9,8);
					box(hedge,x-2.8,g.y1+14,0,x+2.8,g.y1+15.5,1.3,8);
				}
				box(hedge,mid+side*(g.x1-g.x0)*.5+side*5-.8,g.y0+2,0,mid+side*(g.x1-g.x0)*.5+side*5+.8,g.y1,1.1,8);
				if(painted) for(i in 0...4) puddle(mid+side*(.6+i%2*.6),g.y1+2+i*5.2+(side>0 ? 2.5 : 0),i+(side>0 ? 3 : 0));
				else for(i in 0...6) box(puddles,mid+side*(1+i%2)*.5-.3,g.y1+1.5+i*2.6,-.04,mid+side*(1+i%2)*.5+.3,g.y1+2.7+i*2.6,-.025,4);
			}
		}
		finish(path,texture("slate"),true);
		finish(hedge,texture("hedge"),true);
		if(painted) finish(puddles,FoyerArt.finished("manor/puddle.png",palette,true).toIndexTexture(true,false),true,true);
		else finish(puddles,FoyerArt.material(Palette.NAVY,12).toIndexTexture(false,true),true);
		// Counted from the courtyard's middle, so the railings before the front doors never move.
		for(i in -Math.floor((center-courtWest)/1.5)...Math.floor((courtEast-center)/1.5)+1) {
			var x=center+i*1.5;
			if(court!=null && Math.abs(x-center)<FrontDrive.PIER) continue; // the gates
			box(fence,x-.045,front,0,x+.045,front+.1,2.8,3);
			if((i+28)%5==0) box(fence,x-.2,front-.2,0,x+.2,front+.3,3.15,4);
		}
		for(z in [.65,2.2]) {
			if(court==null) box(fence,courtWest,front,z,courtEast,front+.1,z+.07,3);
			else {
				box(fence,courtWest,front,z,center-FrontDrive.PIER,front+.1,z+.07,3);
				box(fence,center+FrontDrive.PIER,front,z,courtEast,front+.1,z+.07,3);
			}
		}
		if(westward) {
			// Along the west side too, meeting the front railings at a corner post.
			var north=map.height+20;
			for(i in 0...Math.floor((north-front)/1.5)+1) {
				var y=front+i*1.5;
				box(fence,courtWest,y-.045,0,courtWest+.1,y+.045,2.8,3);
				if(i%5==0) box(fence,courtWest-.2,y-.2,0,courtWest+.3,y+.2,3.15,4);
			}
			for(z in [.65,2.2]) box(fence,courtWest,front,z,courtWest+.1,north,z+.07,3);
		}
		for(g in gardens) {
			var mid=(g.x0+g.x1)/2,far=g.y1+24;
			for(i in 0...61) {
				var x=mid-45+i*1.5;
				box(fence,x-.045,far,0,x+.045,far+.1,2.8,3);
				if(i%5==0) box(fence,x-.2,far-.2,0,x+.2,far+.3,3.15,4);
			}
			for(z in [.65,2.2]) box(fence,mid-45,far,z,mid+45,far+.1,z+.07,3);
		}
		finish(fence,texture("iron"),true);
		// Transparent trees share the game's palette and upright face-sprite rendering.
		var treeTextures=[for(name in CourtyardTrees.SPECIES.concat(CourtyardTrees.SPECIALS))
			name => FoyerArt.texture(true,false,"sprites/"+name+".png",palette,256,512,0,1,true)];
		function plant(name:String,flipped:Bool,x:Float,y:Float,height:Float,visibility:Float):Void {
			var tree=new render.BuildSprite(treeTextures.get(name),lut,1,height*.5,height,parent);
			tree.mesh.scaleX=flipped ? -1 : 1;
			tree.setPosition(x,y,-.25); tree.shader.visibility=visibility; tree.shader.shareStorm(light,1);
			exterior.push(tree.shader); trees.push(tree);
		}
		// Only the original rows can contain the hidden character.
		function own(i:Int,x:Float,y:Float,height:Float,visibility:Float):Void
			plant(CourtyardTrees.textureName(i),CourtyardTrees.flipped(i),x,y,height,visibility);
		function more(i:Int,x:Float,y:Float,height:Float,visibility:Float):Void {
			var slot=i%CourtyardTrees.TOTAL;
			plant(CourtyardTrees.ordinaryName(slot),CourtyardTrees.flipped(slot),x,y,height,visibility);
		}
		for(i in 0...CourtyardTrees.ROW_COUNT) {
			// Staggered rows give the silhouettes real depth beyond each window.
			var x=center-48+(i%12)*8+fx.nextFloat()*3, y=-18-Std.int(i/12)*12-fx.nextFloat()*5;
			// The ones that would stand in the drive stand beyond its gates.
			if(inCourt(x,4)) y-=farther;
			own(i,x,y,12+fx.nextFloat()*7,.16);
		}
		for(i in 0...CourtyardTrees.ROW_COUNT) {
			var east=i<24;
			var x=east?map.width+4+Std.int(i/12)*10+fx.nextFloat()*3:center-30+(i-24)*7;
			var y=east?-5+(i%12)*5:map.height+7+fx.nextFloat()*8;
			// Beside a house narrower than its drive, on the far side of that.
			if(east && y<=0 && inCourt(x,2)) x+=court.x1-map.width;
			own(i+CourtyardTrees.ROW_COUNT,x,y,12+fx.nextFloat()*7,.12);
		}
		if(drive!=null) {
			for(i in 0...drive.trees.length) more(i*5+1,drive.trees[i].x,drive.trees[i].y,drive.trees[i].tall,.12);
			// Woods beyond the railings, and on the lawns to either side of the drive.
			var wood=new rng.Xoshiro128ss(3301,87,6120,944), n=0;
			for(row in 0...2) for(i in 0...Std.int((courtEast-courtWest+30)/7)) more(n++,courtWest-15+i*7+row*3.5+wood.nextFloat()*3,front-9-row*9-wood.nextFloat()*4,12+wood.nextFloat()*7,.14);
			for(side in [-1,1]) for(row in 0...2) for(i in 0...7) {
				var x=center+side*(FrontDrive.HALF+6+row*9+wood.nextFloat()*4);
				if(x>courtWest+2 && x<courtEast-2) more(n++,x,-14-i*7-row*3-wood.nextFloat()*3,11+wood.nextFloat()*6,.14);
			}
			// And past the railings at both ends.
			for(i in 0...9) for(side in [courtWest-5,courtEast+5]) more(n++,side+wood.nextFloat()*5*(side<center ? -1 : 1),front+5+i*7+wood.nextFloat()*3,12+wood.nextFloat()*7,.14);
		}
		for(g in gardens) for(i in 0...30) {
			// Behind the garden fence, then down both sides of the lawns.
			var mid=(g.x0+g.x1)/2, side=i%2==0?-1:1;
			var x=i<14 ? mid-46+i*7+fx.nextFloat()*3 : mid+side*(16+Std.int((i-14)/2)*5+fx.nextFloat()*3);
			var y=i<14 ? g.y1+27+fx.nextFloat()*7 : g.y1+17+fx.nextFloat()*4;
			more(i,x,y,11+fx.nextFloat()*8,.12);
		}
		if(westward) {
			// Two staggered rows beyond the west railings, turning the corner to meet the ones in front.
			// They have a generator of their own, so adding them never moves the others.
			var wood=new rng.Xoshiro128ss(2203,61,9176,455), spots:Array<{x:Float,y:Float}>=[];
			for(row in 0...2) {
				for(i in 0...Std.int((map.height+40)/8)) spots.push({x:courtWest-3-row*11-wood.nextFloat()*5,y:-14+i*8+row*4+wood.nextFloat()*3});
				for(i in 0...Std.int((center-48-courtWest+10)/8)) spots.push({x:courtWest-10+i*8+row*4+wood.nextFloat()*3,y:-18-row*12-wood.nextFloat()*5});
			}
			for(i in 0...spots.length) more(i,spots[i].x,spots[i].y,12+wood.nextFloat()*7,.16);
		}
		var dome=new MeshBuilder();
		// A sky enclosure must not put an opaque front face across the windows.
		panel(dome,west,east,-75-farther,-2,65,0);
		box(dome,west-1,-76-farther,-2,west,map.height+50,65,0);
		box(dome,east,-76-farther,-2,east+1,map.height+50,65,0);
		box(dome,west,-76-farther,64,east,map.height+50,65,0);
		panel(dome,west,east,map.height+50,-2,65,0);
		var ramp=palette.skyRamp(), steps=hxd.Pixels.alloc(ramp.length,1,hxd.PixelFormat.RGBA);
		for(i in 0...ramp.length) steps.setPixel(i,0,0xFF000000|ramp[i]);
		var rampTexture=h3d.mat.Texture.fromPixels(steps); rampTexture.filter=Nearest; rampTexture.wrap=Clamp;
		sky=new SkyShader(drawn.clouds(),rampTexture,ramp.length,bolts[0],art.LightningArt.SPAN_X,art.LightningArt.SPAN_Y);
		var skyMaterial=h3d.mat.Material.create();
		skyMaterial.mainPass.enableLights=false; skyMaterial.shadows=false; skyMaterial.mainPass.culling=None;
		skyMaterial.mainPass.addShader(sky);
		new h3d.scene.Mesh(dome.toPrimitive(),skyMaterial,parent);

		var drops=new IndexCanvas(128,128);
		for(i in 0...22) {
			var x=fx.below(128),y=fx.below(128);
			for(j in 0...3+fx.below(5)) drops.set((x+Std.int(j/3))%128,(y+j)%128,Palette.index(Palette.NAVY,10+j%3));
		}
		var rainTex=drops.toIndexTexture(true,true);
		// Clip sheets against every room, so later manor extensions remain indoors.
		function shelteredSheet(b:MeshBuilder,ax:Float,ay:Float,bx:Float,by:Float):Void {
			var length=Math.sqrt((bx-ax)*(bx-ax)+(by-ay)*(by-ay)),steps=Std.int(Math.ceil(length));
			for(j in 0...steps) {
				var t0=j/steps,t1=(j+1)/steps;
				var xa=ax+(bx-ax)*t0,ya=ay+(by-ay)*t0,xb=ax+(bx-ax)*t1,yb=ay+(by-ay)*t1;
				var base=RainShelter.base(map,(xa+xb)/2,(ya+yb)/2);
				b.quad(new Point(xa,ya,22),new Point(xb,yb,22),new Point(xb,yb,base),new Point(xa,ya,base),
					new UV(t0*7,0),new UV(t1*7,0),new UV(t1*7,(22-base)*5/22),new UV(t0*7,(22-base)*5/22),new Point(0,1,0),2);
			}
		}
		var rainWest=Math.min(center-55,courtWest-20), rainEast=Math.max(center+55,courtEast+20);
		// Out on the drive the rain falls all round the player, but not through the roofs there.
		function courtSheet(b:MeshBuilder,ax:Float,ay:Float,bx:Float,by:Float):Void {
			var length=Math.sqrt((bx-ax)*(bx-ax)+(by-ay)*(by-ay)), across=bx-ax, along=by-ay, step=.2, n=Math.ceil(length/step);
			// A piece that's partly under a roof stops there.
			function base(k:Float):Float {
				var z=0.;
				for(e in [-.5,0,.5]) z=Math.max(z,RainShelter.base(map,ax+across*(k+e/n),ay+along*(k+e/n)));
				return z;
			}
			var from=0, low=base(.5/n);
			for(i in 1...n+1) {
				var next=i==n ? -1. : base((i+.5)/n);
				if(next==low) continue;
				var t0=from/n, t1=i/n, u0=t0*length*.2, u1=t1*length*.2, v=(24-low)*5/26;
				b.quad(new Point(ax+across*t0,ay+along*t0,24),new Point(ax+across*t1,ay+along*t1,24),new Point(ax+across*t1,ay+along*t1,low),new Point(ax+across*t0,ay+along*t0,low),
					new UV(u0,0),new UV(u1,0),new UV(u1,v),new UV(u0,v),new Point(along==0 ? 0 : 1,along==0 ? 1 : 0,0),2);
				from=i;
				low=next;
			}
		}
		if(court!=null) for(i in 0...10) {
			// Every tenth sheet shares a mesh, and so its speed.
			var b=new MeshBuilder(), y=-.5-i*3., x=court.x0-28.5+i*3;
			while(y>court.y0-12) { courtSheet(b,rainWest,y,rainEast,y); y-=30; }
			while(x<court.x1+30) { courtSheet(b,x,court.y0-12,x,-.05); x+=30; }
			if(westward) {
				var x=-.5-i*3, y0=-32., y1=map.height+20.;
				b.quad(new Point(x,y0,24),new Point(x,y1,24),new Point(x,y1,-2),new Point(x,y0,-2),
					new UV(0,0),new UV((y1-y0)*.2,0),new UV((y1-y0)*.2,5),new UV(0,5),new Point(1,0,0),2);
			}
			var sh=mesh(b,rainTex,1,true).material.mainPass.getShader(BuildShader);
			sh.rainAround=true; sh.visibility=.15; sh.shareStorm(light,WET); rain.push(sh);
		}
		else for(i in 0...10) {
			var b=new MeshBuilder(); panel(b,rainWest,rainEast,-.5-i*3,-2,24,2,(rainEast-rainWest)*.2,5);
			if(westward) {
				var x=-.5-i*3, y0=-32., y1=map.height+20.;
				b.quad(new Point(x,y0,24),new Point(x,y1,24),new Point(x,y1,-2),new Point(x,y0,-2),
					new UV(0,0),new UV((y1-y0)*.2,0),new UV((y1-y0)*.2,5),new UV(0,5),new Point(1,0,0),2);
			}
			var m=mesh(b,rainTex,1,true),sh=m.material.mainPass.getShader(BuildShader);
			sh.visibility=.15; sh.shareStorm(light,WET); rain.push(sh);
		}
		// Over a glass roof, leaving out whatever part of the house rises above it.
		function overhead(b:MeshBuilder,x0:Float,x1:Float,y:Float,base:Float):Void {
			var from=-1.;
			for(x in Std.int(x0)...Std.int(x1)+1) {
				var open=x<x1 && RainShelter.base(map,x+.5,y)<=base+.01;
				if(open && from<0) from=x;
				if(open || from<0) continue;
				var u0=(from-x0)/(x1-x0)*4,u1=(x-x0)/(x1-x0)*4;
				b.quad(new Point(from,y,24),new Point(x,y,24),new Point(x,y,base),new Point(from,y,base),
					new UV(u0,0),new UV(u1,0),new UV(u1,4),new UV(u0,4),new Point(0,1,0),2);
				from=-1;
			}
		}
		// Rain sheets sit outside glazed rooms, including above their roofs.
		for(room in StormLight.glassRooms(map)) {
			var x0=room.x0,y0=room.y0,x1=room.x1,y1=room.y1;
			for(i in 0...6) {
				var b=new MeshBuilder(),gap=1+i*2;
				shelteredSheet(b,x0-6,y0-gap,x1+6,y0-gap);
				shelteredSheet(b,x0-6,y1+gap,x1+6,y1+gap);
				shelteredSheet(b,x1+gap,y0-6,x1+gap,y1+6);
				shelteredSheet(b,x0-gap,y0-6,x0-gap,y1+6);
				overhead(b,x0,x1,y0+(y1-y0)*i/6,room.top+.2);
				var sh=mesh(b,rainTex,1,true).material.mainPass.getShader(BuildShader);
				sh.visibility=.1;sh.shareStorm(light,WET);rain.push(sh);beside.push(sh);
			}
		}
		// And outside the windows that don't look south or west from the edge of the map.
		if(walls.length>0) for(i in 0...8) {
			var b=new MeshBuilder();
			for(r in walls) {
				var out=r.at-r.inward*(1.6+i*2.5), a0=r.a0-14, a1=r.a1+14;
				if(r.axis==0) shelteredSheet(b,out,a0,out,a1) else shelteredSheet(b,a0,out,a1,out);
			}
			var sh=mesh(b,rainTex,1,true).material.mainPass.getShader(BuildShader);
			sh.visibility=.1;sh.shareStorm(light,WET);rain.push(sh);beside.push(sh);
		}
		// Under an open roof the rain starts at the eaves, on every side that isn't house.
		for(room in StormLight.openRooms(map)) for(i in 0...7) {
			var b=new MeshBuilder(),gap=.6+i*2.5;
			shelteredSheet(b,room.x0-22,room.y1+gap,room.x1+22,room.y1+gap);
			shelteredSheet(b,room.x0-gap,room.y0+.02,room.x0-gap,room.y1+18);
			shelteredSheet(b,room.x1+gap,room.y0+.02,room.x1+gap,room.y1+18);
			var sh=mesh(b,rainTex,1,true).material.mainPass.getShader(BuildShader);
			sh.visibility=.1;sh.shareStorm(light,WET);rain.push(sh);
		}
	}

	/** Lets lightning into everything built so far, wherever it can reach. **/
	public function lightWorld(shaders:Array<BuildShader>):Void
		for(sh in shaders) sh.shareStorm(light);

	function shareOpenings():Void {
		light.mapCells(map.width,map.height,StormLight.cells(map),StormLight.roofs(map));
		for(i in 0...openings.length) {
			var o=openings[i];
			light.panes[i].set(o.a0,o.a1,o.b0,o.b1);
			light.grids[i].set(o.axis,o.at,o.barsA,o.barsB);
			light.bars[i].set(o.fromA,o.fromB,o.barHalf,o.reach);
			light.rows[i].set(o.every,o.wide,0,0);
		}
		var posts=StormLight.posts(map);
		for(i in 0...posts.length) light.posts[i].set(posts[i].x,posts[i].y,posts[i].radius,posts[i].top);
	}

	/** Whether an open room is on the first storey, where it has a garden outside. **/
	function onFirstStorey(room:StormLight.AiryRoom):Bool {
		for(cy in Std.int(room.y0)...Std.int(room.y1)) for(cx in Std.int(room.x0)...Std.int(room.x1)) {
			var s=map.sectorAt(cx,cy);
			if(s!=null && s.wallTex=="open" && s.floorZ<room.top && s.ceilZ>room.floor) return true;
		}
		return false;
	}

	/** Whether a cell is clear of the house and its walls. **/
	function openGround(cx:Int,cy:Int):Bool {
		for(dy in -1...2) for(dx in -1...2) if(map.stackAt(cx+dx,cy+dy).length>0) return false;
		return true;
	}

	static function panel(b:MeshBuilder,x0:Float,x1:Float,y:Float,z0:Float,z1:Float,shade:Float,u:Float=1,v:Float=1):Void {
		b.quad(new Point(x0,y,z1),new Point(x1,y,z1),new Point(x1,y,z0),new Point(x0,y,z0),
			new UV(0,0),new UV(u,0),new UV(u,v),new UV(0,v),new Point(0,1,0),shade);
	}
	/** A flat lead across a window in either kind of wall. **/
	static function line(b:MeshBuilder,from:Point,to:Point,r:Float,along:Float=0):Void {
		var rx=Math.abs(to.x-from.x)>Math.abs(to.y-from.y) ? r : 0., ry=rx>0 ? 0. : r;
		// With `along`, the texture runs that many times down the line instead of across it.
		b.quad(new Point(from.x-rx,from.y-ry,from.z),new Point(from.x+rx,from.y+ry,from.z),new Point(to.x+rx,to.y+ry,to.z),new Point(to.x-rx,to.y-ry,to.z),
			new UV(0,0),along>0?new UV(0,1):new UV(1,0),along>0?new UV(along,1):new UV(1,1),along>0?new UV(along,0):new UV(0,1),rx>0 ? new Point(0,1,0) : new Point(1,0,0),0);
	}

	/** Which way the next strike falls: usually somewhere the player can see, when there's a view of the sky. **/
	function aim(x:Float,y:Float,z:Float,yaw:Float):Float {
		var first=fx.nextFloat()*Math.PI*2;
		if(!fx.chance(.75)) return first;
		for(i in 0...14) {
			// Straight ahead to begin with, then farther and farther round.
			var a=i==0?yaw+(fx.nextFloat()-.5)*.5:yaw+(fx.nextFloat()-.5)*(.6+i*.3);
			for(rise in [.12,.45,.9]) {
				var level=Math.cos(rise);
				if(StormLight.reaches(map,x,y,z+1.6,Math.cos(a)*level,Math.sin(a)*level,Math.sin(rise))) return a;
			}
		}
		return first;
	}

	/**
		A strike on demand, for checking how it looks. With an `age` in seconds it freezes at that moment.
		Otherwise it's ignored right after another strike, which keeps the limit on flashes (§11.4).
	**/
	public function summon(kind:StrikeKind,azimuth:Float,?age:Float):Void {
		if(age==null && frozen==null && strike!=null && strikeAge<2) return;
		clock.postpone();
		start(new Strike(kind,azimuth,fx));
		frozen=age;
	}

	/** Starts a strike, with its thunder to follow. **/
	function start(s:Strike):Void {
		strike=s; strikeAge=0;
		var set=s.kind==Crawler?crawlers:bolts;
		sky.bolt=set[s.variant%set.length];
		var level=Math.cos(s.elevation),ax=Math.cos(s.azimuth),ay=Math.sin(s.azimuth);
		light.light.set(ax*level,ay*level,Math.sin(s.elevation),0);
		// The clouds are lit from the top of the bolt, a little above where the light on the ground comes from.
		var top=Math.min(1.15,s.elevation+.15);
		sky.glow.set(ax*Math.cos(top),ay*Math.cos(top),Math.sin(top),0);
		sky.glowFocus=s.kind==Near?3.2:s.kind==Middle?6.:s.kind==Crawler?3.6:9.;
		sky.boltFrame.set(ax,ay,Math.max(.1,s.scale),s.mirrored?-1:1);
		audio.strike(s);
	}

	public function update(dt:Float,x:Float,y:Float,z:Float,yaw:Float):Void {
		for(tree in trees) tree.turnTo(x,y);
		elapsed+=dt; strikeAge=frozen==null?strikeAge+dt:frozen;
		var due=frozen==null?clock.update(dt):null;
		if(due!=null) start(new Strike(due,aim(x,y,z,yaw),fx));
		showLightning();
		var out=map.outside(Math.floor(x),Math.floor(y));
		for(sh in beside) if(sh.rainAround!=out) sh.rainAround=out;
		for(i in 0...rain.length) rain[i].uvOffset.set(-elapsed*.12+i*.19,-elapsed*(1.15+i*.025));
		var gain=settings.masterVolume*settings.effectsVolume/10000;
		if(settings.muteInBackground && !hxd.Window.getInstance().isFocused) gain=0;
		mix.update(dt,map,openings,x,y,z);
		audio.update(dt,gain,mix);
	}

	function showLightning():Void {
		sky.time=elapsed;
		var flash=strike==null?0.:strike.light(strikeAge);
		light.light.w=flash*17;
		sky.glow.w=flash;
		if(strike==null || strike.kind==Sheet || strike.over(strikeAge)) sky.boltState.set(0,0,0,0);
		else {
			var landed=strikeAge>=Strike.LEADER;
			// Branches carry the first stroke only; the ones after it run down the main channel.
			var second=strike.strokes.length>1 && strikeAge>=strike.strokes[1].at;
			sky.boltState.set(strike.leader(strikeAge),landed?flash:.1,landed?(second?flash*.35:flash*.85):.08,landed?0:1);
		}
	}

	public function stop():Void {
		hxd.Window.getInstance().removeEventTarget(onWindowEvent);
		audio.stop();
	}
	function onWindowEvent(event:hxd.Event):Void {
		// At once, not with the next frame: that may take a while with another program in front.
		if(event.kind==EFocusLost && settings.muteInBackground) audio.stop();
	}

	/** Just under the floors, so nothing shows through them. **/
	static inline var GROUND=-.08;

	/**
		The courtyard gravel: a `slab` just under ground level, out to the edges.
		Under the manor itself it stops wherever any storey has a room below
		ground (a stairwell, a cellar), so looking down the stairs or up in a
		cellar never meets it. Under the rest of the building only its top is
		laid, which the floors above hide anyway. One repeat of its texture is
		`wide` × `deep` meters.
	**/
	function layGround(b:MeshBuilder,slab:(x0:Float,y0:Float,x1:Float,y1:Float)->Void,wide:Float,deep:Float,x0:Float,y0:Float,x1:Float,y1:Float):Void {
		var w=map.width,h=map.height;
		slab(x0,y0,x1,0);
		slab(x0,h,x1,y1);
		slab(x0,0,0,h);
		slab(w,0,x1,h);
		for(cy in 0...h) {
			var run=-1;
			for(cx in 0...w+1) {
				var laid=cx<w && !Lambda.exists(map.stackAt(cx,cy),s->s.floorZ<-.01);
				if(laid && run<0) run=cx;
				if(laid || run<0) continue;
				b.quad(new Point(run,cy,GROUND),new Point(cx,cy,GROUND),new Point(cx,cy+1,GROUND),new Point(run,cy+1,GROUND),
					new UV(run/wide,-cy/deep),new UV(cx/wide,-cy/deep),new UV(cx/wide,(-cy-1)/deep),new UV(run/wide,(-cy-1)/deep),new Point(0,0,1),9);
				run=-1;
			}
		}
	}
}
