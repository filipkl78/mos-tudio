package pl.mostudio.kasa

import android.app.Application
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import pl.mostudio.kasa.data.DefaultCatalog
import pl.mostudio.kasa.data.Employee
import pl.mostudio.kasa.data.PaymentMethod
import pl.mostudio.kasa.data.Role
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.Screen
import pl.mostudio.kasa.ui.ShopTab
import pl.mostudio.kasa.ui.StaffAction

@RunWith(AndroidJUnit4::class)
@Config(sdk = [34])
class KasaLogicTest {
    private lateinit var vm: KasaViewModel
    private val boss = Employee("e1", "Kierownik", "1234", Role.Manager)

    @Before
    fun setUp() {
        val app = ApplicationProvider.getApplicationContext<Application>()
        app.filesDir.listFiles()?.forEach { it.deleteRecursively() }
        vm = KasaViewModel(app)
        // Bez losowej kontroli i pytania „Czy nadal tu jesteś?” — testy mają być powtarzalne.
        vm.shop.settings.update { it.copy(randomCheckEvery = 0, inactivitySeconds = 0) }
        pump()
    }

    @After
    fun tearDown() {
        vm.resetAll()
        pump()
    }

    private fun pay() {
        vm.proceedToPayment()
        if (vm.showBagsDialog) vm.closeBagsAndPay()
        if (vm.screen == Screen.Payment) {
            vm.choosePayment(PaymentMethod.Card)
            advance(10_000)
        }
        pump()
    }

    @Test
    fun sale_withDepositCouponAndLoyalty() {
        vm.start()
        assertTrue(vm.enterCode("2000000000138")) // woda 1,99 + kaucja 0,50, drugi -50%
        assertTrue(vm.enterCode("2000000000138"))
        vm.activateLoyalty("600100200")
        assertTrue(vm.enterCode("2000000000107")) // kawa 24,99, z kartą 19,99
        val t = vm.totals
        assertEquals(199 * 2 + 2499, t.regular)
        assertEquals(99 + 500, t.lineDiscount) // drugi -50% (0,99) + kawa z kartą (5,00)
        assertEquals(100, t.deposits)

        assertTrue(vm.applyCoupon(DefaultCatalog.coupons[0])) // -10% z kartą
        val after = vm.totals
        assertEquals((199 * 2 + 2499 - 599) * 10 / 100, after.couponDiscount)
        assertEquals(after.productsTotal + 100, after.toPay)

        pay()
        assertEquals(Screen.Finished, vm.screen)
        val sale = vm.completed!!
        assertEquals(after.toPay, sale.toPay)
        assertFalse(sale.demo)
        // stan magazynu zmniejszony
        assertEquals(46.0, vm.shop.products.find("2000000000138")!!.stock, 0.0001)
    }

    @Test
    fun depositReturn_voucherCanBeScannedLater_andOnlyOnce() {
        vm.start()
        vm.selectTab(ShopTab.Deposit)
        repeat(5) { i -> vm.addContainer("59000000000$i") }
        assertEquals(250, vm.containersValue)
        vm.finishDepositReturn()
        val voucher = vm.issuedVoucher!!
        assertEquals(250, voucher.amount)
        assertTrue(voucher.code.startsWith("29") && voucher.code.length == 13)
        vm.keepIssuedVoucher()
        vm.resetAll()

        // następne zakupy: skan bonu
        vm.start()
        assertTrue(vm.enterCode("2000000000015")) // mleko 3,49
        assertTrue(vm.enterCode(voucher.code))
        assertEquals(349 - 250, vm.totals.toPay)
        pay()
        assertEquals(Screen.Finished, vm.screen)
        vm.resetAll()

        // drugi raz ten sam bon nie przejdzie
        vm.start()
        vm.enterCode("2000000000015")
        assertFalse(vm.enterCode(voucher.code))
    }

    @Test
    fun voucherWorthMoreThanBasket_givesRemainderVoucher() {
        vm.start()
        vm.selectTab(ShopTab.Deposit)
        repeat(20) { vm.addContainer("code$it") } // 10,00 zł
        vm.finishDepositReturn()
        vm.useIssuedVoucherNow() // okienko bonu blokuje skanowanie, więc najpierw je zamykamy
        assertTrue(vm.enterCode("2000000000015")) // 3,49
        assertEquals(0, vm.totals.toPay)
        vm.proceedToPayment()
        vm.closeBagsAndPay()
        pump()
        assertEquals(Screen.Finished, vm.screen)
        assertEquals(PaymentMethod.VoucherOnly.label, vm.completed!!.method)
        assertEquals(1000 - 349, vm.completedVoucher!!.amount)
    }

    @Test
    fun unknownCodes_lockTransaction_untilStaffUnlocks() {
        vm.start()
        repeat(3) { assertFalse(vm.enterCode("590123412345$it")) }
        assertTrue(vm.locked)
        assertFalse(vm.enterCode("2000000000015")) // zablokowane
        vm.requestStaff(StaffAction.Unlock)
        assertFalse(vm.submitStaffPin("0000"))
        assertTrue(vm.submitStaffPin("1234"))
        assertFalse(vm.locked)
        assertTrue(vm.enterCode("2000000000015"))
        assertEquals(3, vm.unknownCodes.size)
    }

    @Test
    fun alcohol_needsAgeCheck_beforePayment() {
        vm.start()
        vm.enterCode("2000000000169")
        assertTrue(vm.needsAgeCheck)
        vm.proceedToPayment()
        assertEquals(Screen.Shopping, vm.screen)
        assertNotNull(vm.pendingStaffAction)
        assertEquals("Ta prośba jest już nieaktualna", vm.panelApprove(vm.staffRequestId - 1, boss))
        vm.panelApprove(vm.staffRequestId, boss)
        assertFalse(vm.needsAgeCheck)
        pay()
        assertTrue(vm.completed!!.approvals.any { it.contains("Kierownik") })
    }

    @Test
    fun demoMode_skipsPayment_andDoesNotCountOrChangeStock() {
        vm.setDemoMode(true, boss, "test")
        vm.start()
        vm.enterCode("2000000000015")
        vm.proceedToPayment()
        vm.closeBagsAndPay()
        vm.choosePayment(PaymentMethod.Demo)
        advance(3000)
        assertEquals(Screen.Finished, vm.screen)
        assertTrue(vm.completed!!.demo)
        assertEquals(24.0, vm.shop.products.find("2000000000015")!!.stock, 0.0001)
        val now = System.currentTimeMillis()
        val s = vm.shop.sales.summary(0, now + 1000, vm.shop.vouchers.all, vm.shop.ratings.all)
        assertEquals(0, s.count)
        assertEquals(1, s.demoCount)
    }

    @Test
    fun outOfOrder_blocksStart() {
        vm.setOutOfOrder(true, boss, "test", "Awaria terminala")
        vm.start()
        assertEquals(Screen.Welcome, vm.screen)
        vm.requestStaff(StaffAction.EndOutOfOrder)
        assertTrue(vm.submitStaffPin("1234"))
        assertFalse(vm.settings.outOfOrder)
        vm.start()
        assertEquals(Screen.Shopping, vm.screen)
    }

    @Test
    fun returns_refundPaidAmount_andRestock() {
        vm.start()
        vm.enterCode("2000000000152") // cola 6,49 + kaucja 0,50
        vm.enterCode("2000000000152")
        pay()
        val sale = vm.completed!!
        vm.resetAll()
        val stockBefore = vm.shop.products.find("2000000000152")!!.stock
        val r = vm.shop.registerReturn(sale.number, mapOf(0 to 1.0), "Zwrot klienta", "Gotówka", boss).getOrThrow()
        assertEquals(649 + 50, r.total)
        assertEquals(stockBefore + 1, vm.shop.products.find("2000000000152")!!.stock, 0.0001)
        // nie da się zwrócić więcej, niż kupiono
        assertTrue(vm.shop.registerReturn(sale.number, mapOf(0 to 2.0), "", "", boss).isFailure)
        assertNull(vm.shop.registerReturn(sale.number, mapOf(0 to 1.0), "", "", boss).exceptionOrNull())
    }
}
