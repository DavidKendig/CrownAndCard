// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.FoyerArt;
import h3d.col.Point;
import h3d.prim.UV;
import render.MeshBuilder;
import render.Palette;

/** Round cocktail tables: transparent authored tops, brass rims and pedestals. */
class SalonArt {
	static inline var TOP = "tabletops/salon-round.png";

	public static function build(map:GridMap, palette:Palette, mesh:WorldMesh):Void {
		for (p in map.props) if (p.kind == "salonTable") {
			var x = (p.x0+p.x1)/2, y = (p.y0+p.y1)/2, base = p.baseZ == null ? 0. : p.baseZ, z = p.height;
			mesh.enterProp(map, p);
			mesh.picture(TOP, () -> FoyerArt.texture(true, false, TOP, palette, 256, 256, 0, 1, true), true)
				.rect(new Point(p.x0,p.y1,z), new Point(p.x1-p.x0,0,0), new Point(0,p.y0-p.y1,0), 0, 0, 1, 1, new Point(0,0,1), 5);
			var brass = mesh.picture("salon brass", () -> FoyerArt.material(Palette.GOLD,8).toIndexTexture(false,true));
			cylinder(brass,x,y,(p.x1-p.x0)*.475,z-.055,z-.006);
			cylinder(brass,x,y,.065,base+.06,z-.055);
			cylinder(brass,x,y,.28,base+.015,base+.06);
		}
	}

	static function cylinder(b:MeshBuilder,x:Float,y:Float,r:Float,z0:Float,z1:Float):Void {
		for (i in 0...32) {
			var a=i*Math.PI/16, c=(i+1)*Math.PI/16;
			var p0=new Point(x+r*Math.cos(a),y+r*Math.sin(a),z1), p1=new Point(x+r*Math.cos(c),y+r*Math.sin(c),z1);
			WorldMesh.face(b,p0,p1,new Point(p1.x,p1.y,z0),new Point(p0.x,p0.y,z0),new UV(0,0),new UV(1,0),new UV(1,1),new UV(0,1),new Point(Math.cos(a),Math.sin(a),0),6);
			var center=new Point(x,y,z1);
			WorldMesh.face(b,center,p0,p1,center,new UV(0,0),new UV(1,0),new UV(1,1),new UV(0,0),new Point(0,0,1),5);
		}
	}
}
