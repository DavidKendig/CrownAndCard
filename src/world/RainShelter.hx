// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/** Rain starts above the highest roof touching a sheet, including cell boundaries. */
class RainShelter {
 public static function base(map:GridMap,x:Float,y:Float):Float {
  var z=0.;
  for(dx in [-.01,.01]) for(dy in [-.01,.01]) {
   var roof=map.roofAt(Math.floor(x+dx),Math.floor(y+dy));
   if(roof!=null)z=Math.max(z,roof+.2);
  }
  for(s in map.shelters) if(s.top+.05>z && GridMap.under(s,x,y)) z=s.top+.05;
  return z;
 }
}
