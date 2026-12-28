// SPDX-License-Identifier: AGPL-3.0-or-later
package games.baccarat;

import games.baccarat.Tableau;

/** One place on the big road: a win, or only ties when the shoe opened with them, and the ties struck across it. **/
typedef RoadCell = {col:Int, row:Int, side:Side, ties:Int};

/**
	The two boards a baccarat table keeps for each shoe (§6.4). The bead plate has one bead a coup, down the columns.
	The big road leaves the ties out: a streak runs down its own column and the next one starts to the right of it.
	At the sixth row, or above a cell another streak already took, a streak turns right and stays in that row (the
	dragon's tail). A tie is a mark on the last win, or on the first cell while there's none.
**/
class Scoreboard {
	public static inline var ROWS = 6;

	/** Every coup of the shoe, ties included. **/
	public final results:Array<Side> = [];

	public final road:Array<RoadCell> = [];

	/** Column where the current streak started. **/
	var start = 0;

	/** The streak has turned right. **/
	var tail = false;

	public function new() {}

	public function clear():Void {
		results.resize(0);
		road.resize(0);
		start = 0;
		tail = false;
	}

	public function add(side:Side):Void {
		results.push(side);
		var last = road.length > 0 ? road[road.length - 1] : null;
		if (side == Tie) {
			if (last == null) road.push({col: 0, row: 0, side: Tie, ties: 1});
			else last.ties++;
			return;
		}
		if (last == null) road.push({col: 0, row: 0, side: side, ties: 0});
		else if (last.side == Tie) last.side = side; // the first win joins the ties before it
		else if (last.side == side) {
			if (!tail && (last.row + 1 >= ROWS || taken(last.col, last.row + 1))) tail = true;
			road.push(tail ? {col: last.col + 1, row: last.row, side: side, ties: 0} : {col: last.col, row: last.row + 1, side: side, ties: 0});
		} else {
			// A tail may lie along the top row too.
			do start++ while (taken(start, 0));
			tail = false;
			road.push({col: start, row: 0, side: side, ties: 0});
		}
	}

	function taken(col:Int, row:Int):Bool {
		for (c in road) if (c.col == col && c.row == row) return true;
		return false;
	}

	/** Columns the big road takes up. **/
	public var columns(get, never):Int;

	function get_columns():Int {
		var most = 0;
		for (c in road) if (c.col >= most) most = c.col + 1;
		return most;
	}
}
