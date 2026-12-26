// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/** What the Target Range's rack lends. Speeds and rates of fire are the real ones; a reload lasts as long as its animation. **/
class Weapon {
	public static final M16A4 = new Weapon("m16a4", "M16A4", "USMC M16A4", "4x optic", 30, 1.92, 930, .14, 1, 4);
	public static final M60 = new Weapon("m60", "M60", "M60 machine gun", "belt fed", 100, 3.6, 853, 60 / 550, 1.3, 1.5, true, .30);
	public static final M9 = new Weapon("m9", "M9", "M9 pistol", "iron sights", 15, 1.68, 381, .14, 1.5, 1.5);
	public static final P90 = new Weapon("p90", "P90", "FN P90", "ring sight", 50, 2.08, 716, 60 / 900, .5, 1.5, true, .35);
	public static final ALL = [M16A4, M60, M9, P90];

	/** Its sprites' and sound's file names start with this. **/
	public final id:String;
	public final name:String;
	public final title:String;
	public final sights:String;
	public final capacity:Int;
	/** Seconds. **/
	public final reload:Float;
	/** Muzzle velocity in meters per second. **/
	public final speed:Float;
	/** Seconds between shots. **/
	public final cycle:Float;
	/** How far one shot throws the aim, where the rifle's is 1. **/
	public final kick:Float;
	/** Magnification while aiming. **/
	public final zoom:Float;
	/** Fires for as long as the trigger is held. **/
	public final auto:Bool;
	/** The share of the kick that goes sideways. **/
	public final drift:Float;

	function new(id:String, name:String, title:String, sights:String, capacity:Int, reload:Float, speed:Float, cycle:Float, kick:Float, zoom:Float, auto = false, drift = 0.) {
		this.id = id;
		this.name = name;
		this.title = title;
		this.sights = sights;
		this.capacity = capacity;
		this.reload = reload;
		this.speed = speed;
		this.cycle = cycle;
		this.kick = kick;
		this.zoom = zoom;
		this.auto = auto;
		this.drift = drift;
	}
}
