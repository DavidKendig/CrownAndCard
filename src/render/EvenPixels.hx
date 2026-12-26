// SPDX-License-Identifier: AGPL-3.0-or-later
package render;

/**
	Shows a picture drawn in grid pixels with all of them the same size at any
	render resolution: each frame pixel averages the part of the picture it
	covers. Nearest sampling would show every third row twice at 480 lines. At
	720 lines, twice the grid, every pixel is a clean block either way. For the
	weapons, whose sheets are too big to redraw as `art.FoyerArt.resized` does.
**/
class EvenPixels extends hxsl.Shader {
	static var SRC = {
		@param var sheet:Sampler2D;
		@param var size:Vec2;

		/** How much of a texel one frame pixel covers. **/
		@param var cover:Vec2;

		/** The corner texels of the frame that shows, so its neighbors on the sheet stay out of it. **/
		@param var first:Vec2;
		@param var last:Vec2;

		var calculatedUV:Vec2;
		var pixelColor:Vec4;

		function texel(x:Float, y:Float):Vec4 {
			var c = sheet.get((clamp(vec2(x, y), first, last) + 0.5) / size);
			return vec4(c.rgb * c.a, c.a);
		}

		function fragment() {
			// The seam between texels nearest this pixel, and how much of the pixel lies past it.
			var at = calculatedUV * size;
			var seam = floor(at + 0.5);
			var past = saturate((at + cover * 0.5 - seam) / cover);
			var sum = mix(mix(texel(seam.x - 1., seam.y - 1.), texel(seam.x, seam.y - 1.), past.x), mix(texel(seam.x - 1., seam.y), texel(seam.x, seam.y), past.x), past.y);
			pixelColor = vec4(sum.rgb / max(sum.a, 0.001), sum.a);
		}
	}

	public function new() super();

	/** Call each frame with the tile that shows, stretched `scaleX` times across. **/
	public function show(tile:h2d.Tile, scaleX = 1.0):Void {
		var texture = tile.getTexture();
		sheet = texture;
		size.set(texture.width, texture.height);
		cover.set(Math.min(1, 1 / (Resolution.density * scaleX)), Math.min(1, 1 / Resolution.density));
		first.set(tile.x, tile.y);
		last.set(tile.x + tile.width - 1, tile.y + tile.height - 1);
	}
}
