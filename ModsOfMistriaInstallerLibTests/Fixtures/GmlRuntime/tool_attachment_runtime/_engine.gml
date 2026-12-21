// A stand-in for the engine's PlayerAnimationRuntime, cut down to the field
// the seam's hook is about and the method that writes it. The lines of
// set_attachment() are the engine's own, so the shipped seam applies to this
// text the way it applies to the game's. The suite stages the seam onto this
// file before it runs a body.
function PlayerAnimationRuntime() constructor {
    self.attachment = undefined;

    function set_attachment(attachment_name) {
        self.attachment = attachment_name;
    }
}
