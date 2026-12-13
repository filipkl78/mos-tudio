package pl.mostudio.jedzenie

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.lifecycle.viewmodel.compose.viewModel
import pl.mostudio.jedzenie.ui.OrderViewModel
import pl.mostudio.jedzenie.ui.Screen
import pl.mostudio.jedzenie.ui.screens.CartScreen
import pl.mostudio.jedzenie.ui.screens.CheckoutScreen
import pl.mostudio.jedzenie.ui.screens.DishDialog
import pl.mostudio.jedzenie.ui.screens.MenuScreen
import pl.mostudio.jedzenie.ui.screens.OrderStatusScreen
import pl.mostudio.jedzenie.ui.theme.FoodTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            FoodTheme {
                Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                    FoodApp()
                }
            }
        }
    }
}

@Composable
fun FoodApp(vm: OrderViewModel = viewModel()) {
    BackHandler(enabled = vm.screen == Screen.Cart || vm.screen == Screen.Checkout) { vm.back() }

    when (vm.screen) {
        Screen.Menu -> MenuScreen(vm)
        Screen.Cart -> CartScreen(vm)
        Screen.Checkout -> CheckoutScreen(vm)
        Screen.Status -> OrderStatusScreen(vm)
    }

    vm.dishInDialog?.let { dish ->
        DishDialog(
            dish = dish,
            onDismiss = vm::closeDish,
            onAdd = { options, qty, note -> vm.addToCart(dish, options, qty, note) },
        )
    }
}
