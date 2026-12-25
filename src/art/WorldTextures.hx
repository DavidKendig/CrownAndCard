// SPDX-License-Identifier: AGPL-3.0-or-later
package art;

import render.IndexCanvas;
import render.Palette;

/**
	Every wall, floor and prop texture by name (world.MapData.TEXTURES), built
	when first asked for, and the area one repeat covers.
**/
class WorldTextures {
	final palette:Palette;
	final built = new Map<String, h3d.mat.Texture>();

	/** Meters one repeat covers on floors and above the lower wall, across and down. One by one when unlisted. **/
	static final SPANS:Map<String, Array<Float>> = [
		"partyFloor" => [3, 3], "partyCeiling" => [6, 6], "damask" => [3, 1], "damaskUpper" => [3, 1], "damaskTall" => [3, 2.4],
		"creamWall" => [3, 3], "creamUpper" => [3, 3], "creamFloor" => [2, 2], "creamCoffer" => [2, 2], "greenMarble" => [2, 2],
		"books" => [2, 3], "tileWall" => [1, 3], "planks" => [2, 3], "planksUpper" => [2, 3], "brick" => [2, 3], "facade" => [2, 3], "plaster" => [2, 3],
		"casinoCarpet" => [4, 4], "lawn" => [2, 2], "gravel" => [2, 2], "slate" => [2, 2], "hedge" => [2, 2], "iron" => [1, 1],
	];

	static final ONE:Array<Float> = [1, 1];

	public static function span(name:String):Array<Float> {
		var s = SPANS.get(name);
		return s == null ? ONE : s;
	}

	/** Metals and marbles that keep their hue as they darken, for maps with baked light. The first manor keeps its own. **/
	final refined:Bool;

	public function new(palette:Palette, refined = false) {
		this.palette = palette;
		this.refined = refined;
	}

	public function get(name:String):h3d.mat.Texture {
		var t = built.get(name);
		if (t == null) {
			var canvas = refined ? refine(name) : null;
			t = (canvas == null ? paint(name) : canvas).toIndexTexture(false, true);
			built.set(name, t);
		}
		return t;
	}

	/** The refined version of a texture, or null if it has none. **/
	function refine(name:String):Null<IndexCanvas> return switch name {
		// Shades of this gold stay gold; brighter ones turn olive in the shade table.
		case "brass": FoyerArt.material(Palette.GOLD, 8);
		case "flame":
			var c = new IndexCanvas(64, 64);
			for (y in 0...64) for (x in 0...64) c.set(x, y, Palette.index((x * 7 + y * 3) % 5 == 0 ? Palette.FLAME : Palette.IVORY, 15));
			c;
		// Its warm veins land on skin tones, which glow pink in a bright room.
		case "stone", "ivory": paint(name).remapRamp(Palette.SKIN, Palette.IVORY).remapRamp(Palette.ROSE, Palette.IVORY);
		default: null;
	}

	/** Pale cut stone with a soft mottle, for the Entrance Hall's balustrades and plain ceilings. **/
	static function creamStone():IndexCanvas {
		var c = new IndexCanvas(64, 64);
		for (y in 0...64) for (x in 0...64) {
			var a = Math.PI * 2 / 64;
			var n = Math.sin(x * a * 2 + 2 * Math.sin(y * a)) + Math.sin(y * a * 3 + 1.5 * Math.sin(x * a * 2)) + ((x * 13 + y * 29 + x * y) % 7) * .1;
			c.set(x, y, Palette.index(Palette.IVORY, n > 1.2 ? 13 : n < -1.3 ? 11 : 12));
		}
		return c;
	}

	function paint(name:String):IndexCanvas {
		function material(file:String, w:Int, h:Int) return FoyerArt.surface('materials/$file.png', palette, w, h);
		function manor(file:String, w:Int, h:Int) return FoyerArt.surface('manor/$file.png', palette, w, h);
		return switch name {
			case "partyFloor": material("party-floor", 256, 256);
			case "partyWall": material("party-wall", 128, 192);
			case "partyCeiling": material("party-ceiling", 256, 256);
			case "marble": material("manor-floor", 128, 128);
			case "parquet": ProcArt.parquet();
			case "carpet": ProcArt.carpet();
			case "coffer": material("ceiling-coffer", 256, 256);
			case "dome": ProcArt.ceilingDome();
			case "damask": material("manor-wall", 128, 192);
			case "damaskUpper": FoyerArt.surface("materials/manor-wall.png", palette, 128, 128, .06, .59);
			case "damaskTall": FoyerArt.surface("materials/manor-wall.png", palette, 192, 152, .06, .59);
			case "deco": ProcArt.wallDeco();
			case "decoUpper": ProcArt.upperDeco();
			case "green": ProcArt.wallGreen();
			case "greenUpper": ProcArt.upperGreen();
			case "felt": ProcArt.felt();
			case "tableWood": ProcArt.tableWood();
			case "stone", "ivory": material("ivory-marble", 128, 128);
			case "pillarMarble": material("pillar-marble", 256, 256);
			case "stairMarble": material("stair-marble", 256, 256);
			case "banisterWood": material("banister-wood", 256, 256);
			case "ropeBraid": material("braided-rope", 256, 256);
			case "grateMetal": material("grate-steel", 256, 256);
			case "planterCeramic": material("planter-ceramic", 256, 256);
			case "glass": FoyerArt.material(Palette.NAVY, 9);
			case "soil": FoyerArt.material(Palette.NIGHT, 3);
			case "brass": FoyerArt.material(Palette.GOLD, 10);
			case "velvet": FoyerArt.material(Palette.RED, 6);
			case "flame": FoyerArt.material(Palette.IVORY, 15);
			case "creamWall": manor("cream-wall", 192, 192);
			case "creamUpper": manor("cream-upper", 192, 192);
			case "creamFloor": manor("cream-floor", 128, 128);
			case "creamCoffer": manor("cream-coffer", 128, 128);
			case "greenMarble": manor("green-marble", 128, 128);
			case "books": manor("books", 128, 192);
			case "tileWall": manor("tile-wall", 64, 192);
			case "tileFloor": manor("tile-floor", 64, 64);
			case "planks": manor("planks", 128, 192);
			case "planksUpper": manor("planks-upper", 128, 192);
			case "brick": manor("brick", 128, 192);
			case "facade": manor("facade", 128, 192);
			case "plaster": manor("plaster", 128, 192);
			case "casinoCarpet": manor("casino-carpet", 256, 256);
			case "lawn": manor("lawn", 128, 128);
			case "sand": manor("sand", 64, 64);
			case "gravel": material("courtyard-gravel", 128, 128);
			case "slate": material("courtyard-slate", 128, 128);
			case "hedge": material("courtyard-hedge", 128, 128);
			case "iron": FoyerArt.material(Palette.STONE, 4);
			case "enamel": FoyerArt.material(Palette.IVORY, 12);
			case "creamStone": creamStone();
			case "copper": FoyerArt.material(Palette.FLAME, 6);
			case "leather": FoyerArt.material(Palette.RED, 5);
			default: throw 'No texture named "$name"';
		}
	}
}
