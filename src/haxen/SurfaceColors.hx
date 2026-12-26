// SPDX-License-Identifier: AGPL-3.0-or-later
package haxen;

/**
	The color each surface has on Haxen's plan: the average of its picture in
	res/manor. Those without a file there were averaged from what the game
	draws instead.
**/
class SurfaceColors {
	public static final RGB:Map<String, String> = [
		"partyFloor" => "97,79,68", "partyWall" => "54,19,18", "partyCeiling" => "63,37,27",
		"marble" => "124,121,121", "navyMarble" => "17,20,37", "ivory" => "222,216,202", "pillarMarble" => "202,195,180", "stairMarble" => "226,221,207",
		"parquet" => "108,59,30", "carpet" => "109,33,29", "casinoCarpet" => "103,52,35", "coffer" => "56,37,27", "tinCeiling" => "164,143,122",
		"damask" => "59,17,16", "damaskUpper" => "70,12,17", "green" => "26,37,21", "greenUpper" => "11,43,24",
		"books" => "62,32,24", "booksUpper" => "76,40,20", "booksHigh" => "71,37,18",
		"planks" => "71,31,11", "planksUpper" => "73,30,8", "plankCeiling" => "80,42,21", "tableWood" => "67,29,10", "banisterWood" => "69,41,27",
		"tableApron" => "71,39,21", "fascia" => "100,61,29", "flutedWood" => "57,27,13",
		"tileWall" => "195,189,177", "tileUpper" => "213,207,193", "kitchenTile" => "137,133,129", "bathroomTile" => "212,210,203",
		"brick" => "88,51,33", "facade" => "125,119,107", "basementWall" => "67,61,57", "basementFloor" => "60,46,38", "basementCeiling" => "73,58,47",
		"lawn" => "14,54,30", "hedge" => "31,50,53", "gravel" => "54,51,50", "slate" => "59,57,63", "sand" => "227,178,117", "sandbags" => "132,126,116",
		"soil" => "40,29,22", "planterCeramic" => "51,50,43",
		"brass" => "152,81,20", "brassBar" => "141,101,44", "copper" => "173,90,32", "iron" => "64,62,68", "enamel" => "235,231,217",
		"velvet" => "70,12,17", "leather" => "124,25,32", "linen" => "222,213,195", "crapsRubber" => "19,51,30", "flame" => "194,115,47", "lampGlass" => "193,114,46",
		// Painted by the game's code, or from res/materials.
		"dome" => "10,15,34", "deco" => "48,38,38", "decoUpper" => "37,37,50", "felt" => "25,91,50", "glass" => "52,59,99", "ropeBraid" => "69,13,19",
		"grateMetal" => "65,61,53",
		"bedroomCarpet" => "101,55,36", "basementMetal" => "54,46,36", "basementStair" => "67,62,53", "clubPurple" => "182,134,208", "clubTeal" => "113,204,200",
		// Nothing is drawn: the night sky.
		"open" => "18,28,64",
		// Old names, colored like the surfaces that replaced them.
		"stone" => "222,216,202", "creamWall" => "59,17,16", "creamUpper" => "70,12,17", "creamFloor" => "124,121,121", "creamCoffer" => "56,37,27",
		"creamStone" => "222,216,202", "greenMarble" => "17,20,37", "tileFloor" => "212,210,203", "plaster" => "164,143,122",
	];

	/** A CSS color for a texture, gray for a name nobody knows. **/
	public static function css(tex:String, alpha:Float):String {
		var rgb = RGB.get(tex);
		return 'rgba(${rgb == null ? "128,128,128" : rgb},$alpha)';
	}
}
