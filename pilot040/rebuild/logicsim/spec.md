Build a web app called **{APP}**: an editor and live simulator for digital logic circuits.

**Stack.** {STACK}

**Accounts.** Sign up and log in with a username and password. Each user's circuits are private:
nobody else can list, open or change them, even with the URL. Every saved circuit must still be
there after the server restarts.

**Parts.** Each part has a label (editable, shown next to it) and ports: inputs on the left,
outputs on the right. An input with no wire reads 0.
- **Switch**: one output; clicking it in Run mode flips it between 0 and 1.
- **Button**: one output; 1 only while the mouse is held down on it in Run mode.
- **Clock**: one output that flips every half period; the period is set in ms (default 1000).
- **LED**: one input; lit when the input is 1.
- **AND**, **OR**, **XOR**: 2 to 4 inputs (default 2, set per gate), one output. XOR gives 1 when
  an odd number of its inputs are 1.
- **NOT**: one input, one output.
- **7-segment display**: four inputs with weights 1, 2, 4, 8; shows their sum as one hex digit
  `0`–`9`, `A`, `b`, `C`, `d`, `E`, `F`.

**Pages.**
1. **Log in / Sign up.** Every other page needs a login.
2. **My circuits**: a list of the user's circuits with name and last change time. Create, open,
   rename, duplicate and delete (with confirmation).
3. **Editor** for one circuit, with its name at the top:
   - A palette of the 9 parts; drag a part onto the canvas to add it. Parts snap to a grid.
   - Drag parts to move them. Click to select; Delete removes the selection. Deleting a part also
     deletes its wires. Settings (label, input count, clock period) open with a double click.
   - Draw a wire by dragging from one port to another, in either direction. A wire always joins one
     output to one input. An output can feed many inputs; an input takes at most one wire. Refuse
     output-to-output and input-to-input. A wire can be selected and deleted.
   - Mouse wheel zooms; dragging the empty canvas pans; a "Fit" button shows the whole circuit.
   - Changes save on their own; a marker shows "Saved". Reloading shows the same circuit.
   - **Run / Stop.** In Run mode the circuit is locked (no adding, moving, wiring or deleting) and
     values update live: a wire carrying 1 is bright, a wire carrying 0 is dark, LEDs light, the
     display shows its digit, and each gate shows its output. Stop returns to editing; switches keep
     their positions, every other value goes back to 0.
   - Signals propagate until nothing changes. Wires may form loops. If a change has not settled
     after 1000 gate updates (e.g. a NOT whose output feeds its own input), stop the run and show
     "Circuit is unstable".
   - **Truth table**: lists every combination of the Switch values (by label, at most 6 switches)
     and, for each, the value of every LED (by label) once the circuit settles. Rows run from all 0
     to all 1, counting in binary with the first switch (by label, A to Z) as the most significant
     bit. Clocks and buttons count as 0.
   - **Export** downloads the circuit as a file; **Import** on My circuits loads such a file as a
     new circuit.

When you are done, tell me the exact command(s) to start the app and the URL to open.
