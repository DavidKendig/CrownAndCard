// SPDX-License-Identifier: AGPL-3.0-or-later
using System;
using System.Runtime.InteropServices;

namespace CrownAndCard.Launcher;

/**
	The Mac build's controller reader, with the same API as ../src/XInputPad.cs
	(named for it so the shared code needs no change). It reads Apple's
	GameController framework, which sees Xbox, PlayStation and Switch pads, so
	the launcher can be driven from the couch (A or Start plays, LB and RB switch
	tabs, Y toggles the music).
**/
sealed class XInputPad
{
	public const ushort DPadUp = 0x0001, DPadDown = 0x0002, DPadLeft = 0x0004, DPadRight = 0x0008;
	public const ushort Start = 0x0010, Back = 0x0020, LB = 0x0100, RB = 0x0200;
	public const ushort A = 0x1000, B = 0x2000, X = 0x4000, Y = 0x8000;

	ushort previous;

	/** True while any controller is connected (as of the last Poll). **/
	public bool Connected { get; private set; }

	/** Buttons that went down since the last Poll, across all connected controllers. **/
	public ushort Pressed { get; private set; }

	public void Poll()
	{
		ushort now = 0;
		bool any = false;
		GameController.ForEachPad(buttons =>
		{
			any = true;
			now |= buttons;
		});
		Connected = any;
		Pressed = (ushort)(now & ~previous);
		previous = now;
	}

	public bool WasPressed(ushort button) => (Pressed & button) != 0;

	/** GameController.framework through the Objective-C runtime. **/
	static class GameController
	{
		static readonly object Gate = new();
		static bool loaded, available;
		static IntPtr controllerClass;

		static bool EnsureLoaded()
		{
			lock (Gate)
			{
				if (loaded)
					return available;
				loaded = true;
				try
				{
					NativeLibrary.Load("/System/Library/Frameworks/GameController.framework/GameController");
					controllerClass = ObjC.objc_getClass("GCController");
					available = controllerClass != IntPtr.Zero;
					// Keep reading the pad while another window (the game's) is in front.
					if (available && ObjC.Responds(controllerClass, "setShouldMonitorBackgroundEvents:"))
						ObjC.SendBool(controllerClass, ObjC.sel_registerName("setShouldMonitorBackgroundEvents:"), true);
				}
				catch (Exception e)
				{
					Log.Write("Controller support unavailable: " + e.Message);
					available = false;
				}
				return available;
			}
		}

		/** Calls `visit` with the XInput-style button bits of each connected pad that has an extended (Xbox-style) profile. **/
		public static void ForEachPad(Action<ushort> visit)
		{
			if (!EnsureLoaded())
				return;
			var pool = ObjC.objc_autoreleasePoolPush();
			try
			{
				var controllers = ObjC.Get(controllerClass, "controllers");
				var count = (long)ObjC.Get(controllers, "count");
				for (long i = 0; i < count; i++)
				{
					var controller = ObjC.Send(controllers, ObjC.sel_registerName("objectAtIndex:"), (nuint)i);
					var pad = ObjC.Get(controller, "extendedGamepad");
					if (pad != IntPtr.Zero)
						visit(Read(pad));
				}
			}
			finally
			{
				ObjC.objc_autoreleasePoolPop(pool);
			}
		}

		static ushort Read(IntPtr pad)
		{
			ushort buttons = 0;
			void Button(string name, ushort bit)
			{
				var b = ObjC.Get(pad, name);
				if (b != IntPtr.Zero && ObjC.SendReturnsBool(b, ObjC.sel_registerName("isPressed")))
					buttons |= bit;
			}
			Button("buttonA", A);
			Button("buttonB", B);
			Button("buttonX", X);
			Button("buttonY", Y);
			Button("leftShoulder", LB);
			Button("rightShoulder", RB);
			Button("buttonMenu", Start);
			if (ObjC.Responds(pad, "buttonOptions")) Button("buttonOptions", Back);
			var dpad = ObjC.Get(pad, "dpad");
			foreach (var (name, bit) in new[] { ("up", DPadUp), ("down", DPadDown), ("left", DPadLeft), ("right", DPadRight) })
			{
				var b = ObjC.Get(dpad, name);
				if (b != IntPtr.Zero && ObjC.SendReturnsBool(b, ObjC.sel_registerName("isPressed")))
					buttons |= bit;
			}
			return buttons;
		}
	}
}
