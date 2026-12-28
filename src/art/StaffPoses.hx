// SPDX-License-Identifier: AGPL-3.0-or-later
package art;

/** Collar pivots shared by the atlas packer and sprite renderer, in 2x texels. */
class StaffPoses {
	static final LEAN = [[0,16,22,16,0], [0,16,22,16,0], [0,64,85,64,0], [0,66,90,65,0]];
	static final HEIGHT = [180,180,121,163];
	static final BOB = [0,1,-3,-2,0,1,-3,-2];

	public static function neckX(seated:Bool, row:Int, view:Int):Int
		return seated ? 168 - LEAN[row][view] : 72;

	public static function neckY(seated:Bool, row:Int):Int
		return seated ? HEIGHT[row] : 52 + BOB[row];
}
