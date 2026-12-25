// SPDX-License-Identifier: AGPL-3.0-or-later
package render;

/**
	The storm sky (§5.3): rolling cloud, the glow of lightning inside it and the
	bolt itself, all as levels on one palette ramp. It's drawn by direction from
	the eye rather than by position, so the bolt keeps its place among the clouds
	however the player walks, and trees and window bars pass in front of it.
**/
class SkyShader extends hxsl.Shader {
	static var SRC = {
		@global var camera:{
			var position:Vec3;
		};

		var transformedPosition:Vec3;
		var pixelColor:Vec4;

		/** Cloud thickness in red, finer wisps in green; tiles. **/
		@param var clouds:Sampler2D;

		/** The ramp's colors, dark to light. **/
		@param var ramp:Sampler2D;
		@param var rampSteps:Float;

		/** The brightest step a cloud can reach. **/
		@param var cloudTop:Float;

		/** Heat in red, how soon the leader gets there in green, how far out a branch is in blue. **/
		@param var bolt:Sampler2D;
		@param var time:Float;

		/** xyz: direction of the light in the clouds; w: its strength, 0–1. **/
		@param var glow:Vec4;

		/** How tightly the glow gathers round that direction. **/
		@param var glowFocus:Float;

		/** xy: compass direction of the bolt; z: its size; w: -1 when mirrored. **/
		@param var boltFrame:Vec4;

		/** x: how far down it has reached; y: light in the main channel; z: in its branches; w: at the leader's tip. **/
		@param var boltState:Vec4;

		/** Width of the bolt's picture on a plane one meter off, and its height. **/
		@param var boltSpan:Vec2;

		function fragment() {
			var dir = normalize(transformedPosition - camera.position);
			// Clouds lie on a flat ceiling, so they crowd together toward the horizon.
			var plane = dir.xy / (max(dir.z, 0.) + .16);
			var thick = clouds.get(plane * .085 + vec2(time * .0021, time * .0009)).r;
			var wisps = clouds.get(plane * .23 + vec2(time * -.0012, time * .0034)).g;
			var haze = smoothstep(0., .16, dir.z);
			var cloud = mix(.5, thick * .68 + wisps * .32, haze);
			var level = 1.2 + cloud * 4.2;

			// Lightning inside the cloud shows its shape: thin places blaze, thick ones stay dark.
			var toward = max(0., dot(dir, glow.xyz));
			var gathered = exp((toward - 1.) * glowFocus);
			var gaps = pow(1. - cloud, 1.6);
			level += glow.w * (gathered * (4. + 23. * gaps) + 1.5 + 5. * gaps);
			// Cloud stops short of white, which belongs to the bolt.
			level = min(level, cloudTop - 2.5 * cloud);

			if (boltState.x > 0.) {
				var ahead = dot(dir.xy, boltFrame.xy);
				if (ahead > .05) {
					var u = (dir.x * boltFrame.y - dir.y * boltFrame.x) / ahead / boltFrame.z * boltFrame.w;
					var v = dir.z / ahead / boltFrame.z;
					var uv = vec2(u / boltSpan.x + .5, 1. - v / boltSpan.y);
					if (uv.x > 0. && uv.x < 1. && uv.y > 0. && uv.y < 1.) {
						var b = bolt.get(uv);
						if (b.g <= boltState.x) {
							var power = mix(boltState.y, boltState.z, b.b);
							var tip = boltState.w * max(0., 1. - (boltState.x - b.g) * 9.);
							// The channel stays white-hot while its halo swells and fades with the current.
							var heat = b.r;
							var core = smoothstep(.78, .92, heat);
							level += core * min(1., power * 3. + tip) * 24. + heat * heat * (power * 15. + tip * 7.);
						}
					}
				}
			}

			// A checkered edge between levels, the way the clouds would be drawn by hand.
			var px = floor(fragCoord.xy);
			var check = mod(px.x + px.y, 2.) * .5 - .25;
			level = clamp(floor(level + check + .5), 0., rampSteps - 1.);
			pixelColor = vec4(ramp.get(vec2((level + .5) / rampSteps, .5)).rgb, 1.);
		}
	};

	public function new(clouds:h3d.mat.Texture, ramp:h3d.mat.Texture, steps:Int, bolt:h3d.mat.Texture, spanX:Float, spanY:Float) {
		super();
		this.clouds = clouds;
		this.ramp = ramp;
		this.bolt = bolt;
		rampSteps = steps;
		cloudTop = steps - 4;
		glow.set(0, 0, 1, 0);
		glowFocus = 8;
		boltFrame.set(0, 1, 1, 1);
		boltState.set(0, 0, 0, 0);
		boltSpan.set(spanX, spanY);
	}
}
