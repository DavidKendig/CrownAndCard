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

	public static function source(path:String):hxd.Pixels {
		var px = decoded.get(path);
		if (px == null) decoded.set(path, px = hxd.Res.load(path).toImage().getPixels());
		return px;
	}

	/** Lets the decoded sources go once the world is built. **/
	public static function release():Void decoded = new Map();

	/** Full-bleed surface imports have no transparent sprite gutters. */
	public static function surface(path:String, palette:Palette, w:Int, h:Int, fromY:Float=0, toY:Float=1, transparent:Bool=false):IndexCanvas {
		var source = source(path);
		var result = new IndexCanvas(w,h), colors = new Map<Int,Int>();
		for (y in 0...h) for (x in 0...w) {
			var c = source.getPixel(Std.int((x+.5)*source.width/w),Std.int((fromY+(y+.5)/h*(toY-fromY))*source.height));
			if(transparent && (c >>> 24)<128) continue;
			var rgb = c & 0xFFFFFF;
			if (!colors.exists(rgb)) colors.set(rgb,palette.nearest((c>>16)&255,(c>>8)&255,c&255,1));
			result.set(x,y,colors.get(rgb));
		}
		return result;
	}

	/** A picture stored at its final size and in the game's colors (tools/manor/import_art.py), pixel for pixel. **/
	public static function finished(path:String, palette:Palette, transparent = false):IndexCanvas {
		var px = source(path);
		return surface(path, palette, px.width, px.height, 0, 1, transparent);
	}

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
		var shader = new BuildShader(surface(path,palette,w,h).toIndexTexture(false,false),lut,false);
		mat.mainPass.addShader(shader); new h3d.scene.Mesh(mb.toPrimitive(),mat,parent);
		return shader;
	}
}
