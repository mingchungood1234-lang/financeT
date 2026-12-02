import UIKit
import receive_sharing_intent

/**
 * iOS Share Extension powered by receive_sharing_intent.
 * Allows iOS users to tap Share on a TNG eWallet QR receipt screenshot
 * or a monthly bank PDF/CSV statement (CIMB, HLB, TNG, Wise) and send it
 * directly into FinanceT via the shared App Group (`group.com.financet.app`).
 */
class ShareViewController: RSIShareViewController {
    override func shouldAutoRedirect() -> Bool {
        return true
    }
}
