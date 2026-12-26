// SPDX-License-Identifier: AGPL-3.0-or-later
package art;

import render.IndexCanvas;
import render.Palette;
import render.BuildShader;
import render.MeshBuilder;
import h3d.col.Point;
import h3d.prim.UV;

class FoyerArt {
	/** Sources decoded so far: decoding a PNG is most of the loading time, and many are used more than once. **/
	static var decoded = new Map<String, hxd.Pixels>();

	static var loading = true;

	/** A picture's pixels, to read only: they're shared. **/
	public static function source(path:String):hxd.Pixels {
		var px = decoded.get(path);
		if (px == null) {
			px = hxd.Res.load(path).toImage().getPixels();
			if (!loading) decoded.clear();
			decoded.set(path, px);
		}
		return px;
	}

	/**
		Lets the decoded sources go once the world is built. From then on only
		the last one stays, which is enough when a new render resolution draws
		everything again: pictures used twice are used twice in a row.
	**/
	public static function release():Void {
		decoded = new Map();
		loading = false;
	}

	/** Full-bleed surface imports have no transparent sprite gutters. */
	public static function surface(path:String, palette:Palette, w:Int, h:Int, fromY:Float=0, toY:Float=1, transparent:Bool=false):IndexCanvas {
		var source = source(path);
		var result = new IndexCanvas(w,h);
		for (y in 0...h) for (x in 0...w) {
			var c = source.getPixel(Std.int((x+.5)*source.width/w),Std.int((fromY+(y+.5)/h*(toY-fromY))*source.height));
			if(transparent && (c >>> 24)<128) continue;
			result.set(x,y,palette.nearestRgb(c));
		}
		return result;
	}

	/** A picture stored at its final size and in the game's colors (tools/manor/import_art.py), pixel for pixel. **/
	public static function finished(path:String, palette:Palette, transparent = false):IndexCanvas {
		var px = source(path);
		return surface(path, palette, px.width, px.height, 0, 1, transparent);
	}

	/**
		A picture averaged to `w` × `h` pixels in the game's colors, each pixel
		opaque or clear. For art drawn in grid pixels, with nothing finer to
		import: at a whole multiple of its size it comes out pixel for pixel, and
		between those it keeps its lines even, where nearest sampling would show
		every third row twice.
	**/
	public static function resized(source:hxd.Pixels, palette:Palette, w:Int, h:Int):hxd.Pixels {
		var out = hxd.Pixels.alloc(w, h, hxd.PixelFormat.RGBA), sx = source.width / w, sy = source.height / h;
		for (y in 0...h) {
			var y0 = y * sy, y1 = y0 + sy, top = Std.int(y0 + 1e-6), bottom = Std.int(Math.min(source.height, Math.ceil(y1 - 1e-6)));
			for (x in 0...w) {
				var x0 = x * sx, x1 = x0 + sx, right = Std.int(Math.min(source.width, Math.ceil(x1 - 1e-6)));
				var r = 0., g = 0., b = 0., solid = 0.;
				for (yy in top...bottom) for (xx in Std.int(x0 + 1e-6)...right) {
					var c = source.getPixel(xx, yy);
					var part = (Math.min(x1, xx + 1) - Math.max(x0, xx)) * (Math.min(y1, yy + 1) - Math.max(y0, yy)) * (c >>> 24) / 255;
					solid += part;
					r += part * ((c >> 16) & 255);
					g += part * ((c >> 8) & 255);
					b += part * (c & 255);
				}
				if (solid < sx * sy * .5) out.setPixel(x, y, 0);
				else out.setPixel(x, y, 0xFF000000 | palette.colors[palette.nearestRgb(Math.round(r / solid) << 16 | Math.round(g / solid) << 8 | Math.round(b / solid))]);
			}
		}
		return out;
	}

	/** Authored art as a 2D tile, `w` × `h` grid units, drawn at the render resolution (render.Resolution). **/
	public static function surfaceTile(path:String, palette:Palette, w:Int, h:Int, fromY:Float = 0, toY:Float = 1, transparent:Bool = false):h2d.Tile
		return render.Resolution.tile(w, h, (pw, ph) -> surface(path, palette, pw, ph, fromY, toY, transparent).toColorPixels(palette));

	/** Authored art as a world texture: `w` × `h` texels at 480 lines, twice that at 720 (render.Resolution). **/
	public static function texture(transparentZero:Bool, repeat:Bool, path:String, palette:Palette, w:Int, h:Int, fromY:Float = 0, toY:Float = 1,
			transparent:Bool = false):h3d.mat.Texture
		return render.Resolution.texture(w, h, repeat, (pw, ph) -> surface(path, palette, pw, ph, fromY, toY, transparent).toIndexPixels(transparentZero));

	public static function material(ramp:Int, step:Int):IndexCanvas {
		var result = new IndexCanvas(64,64);
		for (y in 0...64) for (x in 0...64)
			result.set(x,y,Palette.index(ramp,step + ((x*13+y*7)%31==0 ? 1 : 0)));
		return result;
	}

	/** A fixed world plane (door and desk artwork never rotate toward the camera), parallel to the X axis at `y`. */
	public static function panel(path:String, w:Int, h:Int, x0:Float, x1:Float, y:Float, z0:Float, z1:Float, facesNorth:Bool,
			palette:Palette, lut:h3d.mat.Texture, parent:h3d.scene.Object):BuildShader {
		var mb = new MeshBuilder();
		var a = facesNorth ? x1 : x0, b = facesNorth ? x0 : x1;
		mb.quad(new Point(a,y,z1),new Point(b,y,z1),new Point(b,y,z0),new Point(a,y,z0),
			new UV(0,0),new UV(1,0),new UV(1,1),new UV(0,1),new Point(0,facesNorth?1:-1,0),4);
		var mat = h3d.mat.Material.create(); mat.mainPass.enableLights=false; mat.shadows=false; mat.mainPass.culling=None;
		var shader = new BuildShader(texture(false,false,path,palette,w,h),lut,false);
		mat.mainPass.addShader(shader); new h3d.scene.Mesh(mb.toPrimitive(),mat,parent);
		return shader;
	}
}
