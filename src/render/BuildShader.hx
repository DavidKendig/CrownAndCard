// SPDX-License-Identifier: AGPL-3.0-or-later
package render;

/**
	The Build-style surface shader (§5.4, §13.5).

	1. Reads a palette index from `indexMap` (nearest sampling, red channel).
	2. Works out a shade level: per-vertex area shade + object offset
	   + distance × visibility − nearby lights.
	3. Works out how hard lightning strikes the surface: straight in from
	   outdoors, or through the windows and glass of its room.
	4. Looks up the final color in the 256 × 32 shade table for that much
	   lightning. The tables map back into the palette, which gives Build's
	   banded falloff.
**/
class BuildShader extends hxsl.Shader {
	public static inline var MAX_LIGHTS = 8;

	static var SRC = {
		@global var camera:{
			var position:Vec3;
		};

		@input var input:{
			var position:Vec3;
			var uv:Vec2;
			var color:Vec3;
		};

		var transformedPosition:Vec3;
		var relativePosition:Vec3;
		var waterPosition:Vec2;
		var pixelColor:Vec4;
		var calculatedUV:Vec2;
		var vertexShade:Float;
		var vertexVisibility:Float;
		var stormReach:Float;

		@param var indexMap:Sampler2D;
		@param var shadeLut:Sampler2D;

		/** Shade levels added per meter of distance (Build's "visibility"). **/
		@param var visibility:Float;

		/** Added to every pixel of this object (negative = brighter, e.g. candle flames). **/
		@param var shadeOffset:Float;
		@param var opacity:Float;

		/** xyz: unit vector toward the lightning; w: its strength in flash levels, zero between strikes. **/
		@param var storm:Vec4;

		/** For the grounds, trees and rain, which are never inside a room, and how strongly the light falls on them. **/
		@const var stormOpenAir:Bool;
		@param var stormOutside:Float;

		/** Openings (`world.StormLight`): extent, (axis, place, bar spacing), (a bar's place, half width, reach). **/
		@param var stormPane:Array<Vec4, 12>;
		@param var stormGrid:Array<Vec4, 12>;
		@param var stormBars:Array<Vec4, 12>;

		/** Rows of windows: how far apart they start, and how wide each one is. **/
		@param var stormRow:Array<Vec4, 12>;

		/** Columns: center, radius, height. **/
		@param var stormPosts:Array<Vec4, 28>;

		/** Where lightning shines in each cell of the map (`StormUniforms.mapCells`): the map's size in cells, then the texture's. **/
		@const var stormMapped:Bool;
		@param var stormCells:Sampler2D;
		@param var stormSize:Vec4;

		/** 0 for objects standing where lightning can't reach. **/
		@param var stormExposure:Float;

		/** For the picture of a window: its blue glass lights up from behind, like the sky outside. **/
		@const var stormGlass:Bool;

		/** Sprite-sheet frame selection. **/
		@param var uvScale:Vec2;
		@param var uvOffset:Vec2;

		/** xyz = position, w = radius in meters. **/
		@param var lights:Array<Vec4, 8>;

		/**
			Shade levels removed at the center of each light, in `x`. (HXSL can
			only index arrays of whole vec4s with a loop variable.)
		**/
		@param var lightPower:Array<Vec4, 8>;

		@const var alphaTest:Bool;

		/** Rain that falls all round the eye: what's right in front of it is left out, or a drop would fill the view. **/
		@const var rainAround:Bool;
		@const var waterSurface:Bool;
		@const var waterStream:Bool;
		@param var waterTime:Float;
		@param var waterImpacts:Array<Vec4,12>;

		function vertex() {
			if(waterSurface) {
				waterPosition=input.position.xy;
				relativePosition.z += sin(input.position.x*9.+waterTime*2.1)*.004
					+sin(input.position.y*11.-waterTime*2.7)*.004;
			}
			calculatedUV = input.uv * uvScale + uvOffset;
			vertexShade = input.color.x;
			vertexVisibility = input.color.y;
			stormReach = (1. - input.color.z) * stormExposure;
		}

		/** What the storm's map holds for the cell at a point, as bytes. **/
		function stormCell(at:Vec2, copy:Float):Vec4 {
			var cell = clamp(floor(at), vec2(0., 0.), stormSize.xy - 1.) + vec2(.5, .5 + stormSize.y * copy);
			return floor(stormCells.getLod(cell / stormSize.zw, 0.) * 255. + .5);
		}

		/** Lightning on one color of this surface, in flash levels before the room's own shelter. **/
		function lightning(index:Float):Float {
			var p = transformedPosition, l = storm.xyz;
			// Flat faces need no stored normals: the slope across the pixel gives one, turned toward the eye.
			var n = normalize(cross(dFdx(p), dFdy(p)));
			if (dot(n, camera.position - p) < 0.) n = -n;
			var facing = clamp(dot(n, l) * 1.35, 0., 1.);
			var outside = .26 + .74 * facing;
			if (stormOpenAir) return storm.w * stormOutside * outside;
			// The openings that light this spot, as bits. Read a little off the surface, so a wall belongs to the room it faces.
			var q = p + n * .05, bits = 0., top = 0., lid = 0., outdoors = 0.;
			if (stormMapped) {
				var roof = stormCell(q.xy, 1.);
				if (q.z > roof.b + roof.a / 256. - 128. || min(q.x, q.y) < 0. || q.x > stormSize.x || q.y > stormSize.y) outdoors = 1.;
				for (i in 0...2) {
					var span = stormCell(q.xy, 2. * i);
					if (q.z > span.r + span.g / 256. - 128. && q.z < span.b + span.a / 256. - 128.) {
						var set = stormCell(q.xy, 2. * i + 1.);
						bits = set.r + set.g * 256.;
						top = span.b + span.a / 256. - 128.;
					}
				}
				bits *= 1. - outdoors;
				// Nothing shines through the ceiling: where the light crosses it, a taller part of the room has to begin.
				lid = top + .02;
				var over = p.xy + l.xy * ((top - p.z) / max(l.z, .01));
				for (i in 0...2) {
					var span = stormCell(over, 2. * i);
					if (span.r + span.g / 256. - 128. < top - .05 && span.b + span.a / 256. - 128. > top + .05) lid = 1000.;
				}
			}
			var direct = 0., scattered = 0.;
			for (i in 0...12) {
				var pane = stormPane[i], grid = stormGrid[i], bars = stormBars[i], row = stormRow[i];
				var here = mod(bits, 2.);
				bits = floor(bits * .5);
				if (here > .5) {
					// Follow the light back to the plane of the opening, and see whether it came through.
					var along = l.z, from = p.z, near = vec3(clamp(p.x, pane.x, pane.y), clamp(p.y, pane.z, pane.w), grid.y);
					if (grid.x < .5) {
						along = l.x;
						from = p.x;
						near = vec3(grid.y, clamp(p.y, pane.x, pane.y), clamp(p.z, pane.z, pane.w));
					} else if (grid.x < 1.5) {
						along = l.y;
						from = p.y;
						near = vec3(clamp(p.x, pane.x, pane.y), grid.y, clamp(p.z, pane.z, pane.w));
					}
					scattered = max(scattered, 1. - length(p - near) / bars.w);
					if (abs(along) > .001) {
						var t = (grid.y - from) / along;
						var hit = p + l * t;
						var a = hit.x, b = hit.z;
						if (grid.x < .5) a = hit.y;
						if (grid.x > 1.5) b = hit.y;
						if (t > -.05 && hit.z < lid && a > pane.x && a < pane.y && mod(a - pane.x, row.x) < row.y && b > pane.z && b < pane.w) {
							var da = abs(fract((a - bars.x) / grid.z + .5) - .5) * grid.z;
							var db = abs(fract((b - bars.y) / grid.w + .5) - .5) * grid.w;
							if (min(da, db) > bars.z) direct = 1.;
						}
					}
				}
			}
			if (direct > 0.) for (i in 0...28) {
				var post = stormPosts[i];
				var d = post.xy - p.xy;
				var ahead = dot(d, l.xy), flat = max(.001, length(l.xy));
				if (ahead > .1 && ahead < 14. * flat && abs(d.x * l.y - d.y * l.x) < post.z * flat && p.z + l.z * ahead / (flat * flat) < post.w)
					direct = 0.;
			}
			var light = max(direct * (.2 + .8 * facing) + max(0., scattered) * .3, outdoors * outside);
			if (stormGlass) {
				// The navy and night blue ramps (`Palette`).
				var ramp = floor(index / 16.);
				if (abs(ramp - 7.) < .5 || abs(ramp - 13.) < .5) light = .25 + .55 * clamp(dot(n, l) * -1.35, 0., 1.);
			}
			return storm.w * light;
		}

		function fragment() {
			var waterUV=calculatedUV;
			var ripple=0.;
			var foam=0.;
			if(waterSurface) {
				for(i in 0...12) {
					var impact=waterImpacts[i];
					var d=length(waterPosition-impact.xy);
					var fade=max(0.,1.-d/.42)*impact.w;
					ripple+=sin(d*55.-waterTime*13.+impact.z)*fade;
					foam=max(foam,fade*max(0.,sin(d*70.-waterTime*17.+impact.z)));
				}
				waterUV += vec2(sin(waterPosition.y*6.+waterTime),cos(waterPosition.x*7.-waterTime*1.3))*.018
					+vec2(ripple*.008,-ripple*.008);
			}
			if(waterStream) waterUV.y-=waterTime*2.8;
			var texel = indexMap.get(waterUV);
			if (alphaTest && texel.a < 0.5)
				discard;
			if (rainAround && length(transformedPosition - camera.position) < 2.6)
				discard;
			var index = floor(texel.r * 255. + 0.5);
			if(waterSurface && foam>.48) index=138.;
			// Broken silver highlights travel with the flow, instead of reading as solid teal cords.
			if(waterStream && sin(waterUV.y*23.+waterUV.x*12.)>.4) index=140.;
			var shade = vertexShade + shadeOffset + length(transformedPosition - camera.position) * visibility * vertexVisibility;
			if(waterSurface) shade-=ripple*3.;
			if(waterStream) shade-=3.+3.*sin(waterUV.y*19.);
			for (i in 0...8) {
				var l = lights[i];
				var d = length(transformedPosition - l.xyz);
				shade -= lightPower[i].x * max(0., 1. - d / max(l.w, 0.001));
			}
			shade = clamp(floor(shade), 0., 31.);
			var flash = 0.;
			if (storm.w > 0.) flash = clamp(floor(lightning(index) * stormReach + .5), 0., 15.);
			var lut = shadeLut.get(vec2((index + 0.5) / 256., (flash * 32. + shade + 0.5) / 512.));
			var alpha=opacity;
			if(waterSurface) {
				var view=normalize(camera.position-transformedPosition);
				var grazing=pow(1.-abs(view.z),3.);
				alpha=min(.94,opacity+grazing*.22+foam*.15);
			}
			pixelColor = vec4(lut.rgb, alpha);
		}
	};

	public function new(indexMap:h3d.mat.Texture, shadeLut:h3d.mat.Texture, alphaTest:Bool) {
		super();
		this.indexMap = indexMap;
		this.shadeLut = shadeLut;
		this.alphaTest = alphaTest;
		stormGlass=false; rainAround=false; waterSurface=false; waterStream=false; waterTime=0;
		waterImpacts=[for(_ in 0...12) new h3d.Vector4(0,0,0,0)];
		visibility = 0.6;
		shadeOffset = 0;
		opacity = 1;
		stormExposure = 1;
		shareStorm(CALM);
		uvScale.set(1, 1);
		uvOffset.set(0, 0);
		lights = [for (_ in 0...MAX_LIGHTS) new h3d.Vector4(0, 0, -1000, 1)];
		lightPower = [for (_ in 0...MAX_LIGHTS) new h3d.Vector4(0, 0, 0, 0)];
	}

	static final CALM = new StormUniforms();

	/** Lights this surface by a storm, through the windows or (with a strength) in the open air. Every shader reads the same values, so one change moves them all. **/
	public function shareStorm(from:StormUniforms, openAir = 0.):Void {
		storm = from.light;
		stormPane = from.panes;
		stormGrid = from.grids;
		stormBars = from.bars;
		stormRow = from.rows;
		stormPosts = from.posts;
		stormOutside = openAir;
		stormOpenAir = openAir > 0;
		stormMapped = !stormOpenAir && from.cells != null;
		stormCells = from.cells;
		stormSize = from.size;
	}

	/** Copies up to MAX_LIGHTS lights into this shader. **/
	public function setLights(list:Array<SceneLight>):Void {
		for (i in 0...MAX_LIGHTS) {
			if (i < list.length) {
				var l = list[i];
				lights[i].set(l.x, l.y, l.z, l.radius);
				lightPower[i].set(l.power, 0, 0, 0);
			} else {
				lights[i].set(0, 0, -1000, 1);
				lightPower[i].set(0, 0, 0, 0);
			}
		}
	}
}

/** The storm as the shaders see it, shared between all of them. **/
class StormUniforms {
	public final light = new h3d.Vector4(0, 0, 1, 0);
	public final panes = [for (_ in 0...world.StormLight.MAX_OPENINGS) new h3d.Vector4(0, 0, 0, 0)];
	public final grids = [for (_ in 0...world.StormLight.MAX_OPENINGS) new h3d.Vector4(0, 0, 1, 1)];
	public final bars = [for (_ in 0...world.StormLight.MAX_OPENINGS) new h3d.Vector4(0, 0, 0, 1)];
	public final rows = [for (_ in 0...world.StormLight.MAX_OPENINGS) new h3d.Vector4(1000, 1000, 0, 0)];
	public final posts = [for (_ in 0...world.StormLight.MAX_POSTS) new h3d.Vector4(0, 0, 0, 0)];
	public final size = new h3d.Vector4(1, 1, 1, 4);
	public var cells(default, null):Null<h3d.mat.Texture>;

	public function new() {}

	/**
		Tells the shaders where lightning shines (`world.StormLight.cells`). Each lit span takes two copies of the map,
		one above the other: its lowest and highest point in 1/256 m up from -128 m (red and green, blue and alpha),
		then the openings that light it (eight in red, the rest in green). Beside the first span's openings is the height
		the cell is outdoors from (`world.StormLight.roofs`, blue and alpha).
	**/
	public function mapCells(width:Int, height:Int, lit:Array<Array<world.StormLight.LitSpan>>, roofs:Array<Float>):Void {
		inline function level(z:Float):Int return Std.int(Math.max(0, Math.min(65535, Math.round((z + 128) * 256))));
		var px = hxd.Pixels.alloc(width, height * 2 * world.StormLight.MAX_SPANS, hxd.PixelFormat.RGBA);
		px.clear(0);
		for (y in 0...height) for (x in 0...width) {
			var spans = lit[y * width + x], roof = level(roofs[y * width + x]);
			for (i in 0...world.StormLight.MAX_SPANS) {
				var span = i < spans.length ? spans[i] : null;
				var low = span == null ? 0 : level(span.low), high = span == null ? 0 : level(span.high), set = span == null ? 0 : span.openings;
				px.setPixel(x, y + height * 2 * i, (high & 255) << 24 | low >> 8 << 16 | (low & 255) << 8 | high >> 8);
				px.setPixel(x, y + height * (2 * i + 1), (roof & 255) << 24 | (set & 255) << 16 | set >> 8 << 8 | roof >> 8);
			}
		}
		cells = h3d.mat.Texture.fromPixels(px);
		cells.filter = Nearest;
		cells.wrap = Clamp;
		size.set(width, height, px.width, px.height);
	}
}

/** A Build-style light: it lowers the shade level within its radius. **/
typedef SceneLight = {
	var x:Float;
	var y:Float;
	var z:Float;
	var radius:Float;
	var power:Float;
}
