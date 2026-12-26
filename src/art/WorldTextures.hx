// SPDX-License-Identifier: AGPL-3.0-or-later
package art;

import render.IndexCanvas;
import render.Palette;

/**
	Every wall, floor and prop texture by name (world.MapData.TEXTURES), built
	when first asked for, and the area one repeat covers. Maps with baked light
	use the painted surfaces in res/manor, one file per name. Smaller custom maps
	keep the look of the first manor, which the game no longer includes.
**/
class WorldTextures {
	final palette:Palette;
	final built = new Map<String, h3d.mat.Texture>();

	/** Meters one repeat covers across and down on a small map. One by one when unlisted. **/
	static final FIRST_SPANS:Map<String, Array<Float>> = [
		"partyFloor" => [3, 3], "partyCeiling" => [6, 6], "damask" => [3, 3], "damaskUpper" => [3, 1],
	];

	/**
		The painted surfaces and the meters one repeat covers. "damaskUpper" is
		manor/damask-upper.png. tools/manor/import_art.py makes them at these sizes.
	**/
	static final PAINTED:Map<String, Array<Float>> = [
		"marble" => [2, 2], "navyMarble" => [2, 2], "ivory" => [2, 2], "pillarMarble" => [1.25, 2.5], "stairMarble" => [2, 2],
		"damask" => [2, 3], "damaskUpper" => [1.371, 1.219], "coffer" => [2, 2], "carpet" => [.8, .892], "casinoCarpet" => [3, 3], "parquet" => [2, 2],
		"green" => [3, 3], "greenUpper" => [3, 1.215], "partyFloor" => [3, 3], "partyWall" => [6, 4.5], "partyCeiling" => [6, 6],
		"planks" => [3, 3], "planksUpper" => [3, 1.5], "plankCeiling" => [2, 2], "tinCeiling" => [2, 2], "tileWall" => [3, 3], "tileUpper" => [3, 1.5],
		"kitchenTile" => [2, 2], "bathroomTile" => [2, 2], "brick" => [3, 3], "facade" => [3, 3], "books" => [2.25, 3], "booksUpper" => [1.5, 1], "booksHigh" => [1.5, 1.5],
		"basementWall" => [4, 3], "basementFloor" => [4, 3], "basementCeiling" => [3, 3],
		"lawn" => [4, 4], "sand" => [4, 4], "sandbags" => [3, 3], "gravel" => [2, 2], "slate" => [2, 2], "hedge" => [2, 2], "soil" => [1, 1],
		"planterCeramic" => [1, 1], "tableWood" => [1, 1], "tableApron" => [.6, .24], "fascia" => [.5, .4], "flutedWood" => [.35, 1], "banisterWood" => [1, 1], "brass" => [1, 1], "brassBar" => [.64, .08], "iron" => [1, 1],
		"copper" => [1, 1], "leather" => [1, 1], "linen" => [1, 1], "enamel" => [1, 1], "velvet" => [.8, .8], "crapsRubber" => [1.04, .26],
		"flame" => [.12, .24], "lampGlass" => [.18, .38], "liftFloor" => [2.44, 2.44], "globeMap" => [3.02, 1.51],
	];

	/** Surfaces that share a painting, and names from the new manor's first draft. **/
	static final SAME:Map<String, String> = [
		"stone" => "ivory", "creamWall" => "damask", "creamUpper" => "damaskUpper", "creamFloor" => "marble", "creamCoffer" => "coffer",
		"creamStone" => "ivory", "greenMarble" => "navyMarble", "tileFloor" => "bathroomTile", "plaster" => "tinCeiling",
	];

	/** The names that have a look of their own on small maps. **/
	static final FIRST = [
		"partyFloor", "partyWall", "partyCeiling", "marble", "parquet", "carpet", "coffer", "dome", "damask", "damaskUpper", "deco", "decoUpper", "green",
		"greenUpper", "felt", "tableWood", "stone", "ivory", "pillarMarble", "stairMarble", "banisterWood", "ropeBraid", "grateMetal", "planterCeramic",
		"glass", "soil", "brass", "velvet", "flame",
	];

	static final ONE:Array<Float> = [1, 1];

	/** Whether this map uses the painted surfaces throughout. **/
	public final refined:Bool;

	public function new(palette:Palette, refined = false) {
		this.palette = palette;
		this.refined = refined;
	}

	/** The painting a name stands for in this map, or null when a small map's own texture is used. **/
	function painted(name:String):Null<String> {
		if (!refined && FIRST.indexOf(name) >= 0) return null;
		var key = SAME.exists(name) ? SAME.get(name) : name;
		return PAINTED.exists(key) ? key : null;
	}

	/** Whether a name stands for one of the painted surfaces in this map. **/
	public inline function isPainted(name:String):Bool return painted(name) != null;

	/** Meters one repeat of a texture covers, across and down. **/
	public function span(name:String):Array<Float> {
		var key = painted(name), s = key == null ? FIRST_SPANS.get(name) : PAINTED.get(key);
		return s == null ? ONE : s;
	}

	public function get(name:String):h3d.mat.Texture {
		// A small map's own marble and the painting of the same name can both be in use.
		var key = painted(name), slot = key == null ? "first:" + name : key, t = built.get(slot);
		if (t == null) {
			var canvas = key == null ? paint(name) : FoyerArt.finished("manor/" + ~/[A-Z]/g.map(key, r -> "-" + r.matched(0).toLowerCase()) + ".png", palette);
			t = canvas.toIndexTexture(false, true);
			built.set(slot, t);
		}
		return t;
	}

	function paint(name:String):IndexCanvas {
		function material(file:String, w:Int, h:Int) return FoyerArt.surface('materials/$file.png', palette, w, h);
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
			default: throw 'No texture named "$name"';
		}
	}
}
