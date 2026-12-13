package pl.mostudio.jedzenie.ui.screens

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Clear
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.ShoppingCart
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExtendedFloatingActionButton
import androidx.compose.material3.FilledIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationRail
import androidx.compose.material3.NavigationRailItem
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.jedzenie.data.Dish
import pl.mostudio.jedzenie.data.MenuRepository
import pl.mostudio.jedzenie.data.formatPrice
import pl.mostudio.jedzenie.ui.OrderViewModel
import pl.mostudio.jedzenie.ui.Screen

/** Szerokość, od której koszyk jest stale widoczny obok menu (tablet w poziomie). */
val WideLayoutBreakpoint = 900.dp

@Composable
fun MenuScreen(vm: OrderViewModel) {
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val wide = maxWidth >= WideLayoutBreakpoint
        Row(Modifier.fillMaxSize()) {
            CategoryRail(vm)
            Box(
                Modifier
                    .weight(1f)
                    .fillMaxHeight()
            ) {
                Column(Modifier.fillMaxSize()) {
                    MenuHeader(vm)
                    DishGrid(vm, Modifier.weight(1f))
                }
                if (!wide && vm.itemCount > 0) {
                    ExtendedFloatingActionButton(
                        onClick = { vm.goTo(Screen.Cart) },
                        containerColor = MaterialTheme.colorScheme.primary,
                        contentColor = MaterialTheme.colorScheme.onPrimary,
                        icon = { Icon(Icons.Filled.ShoppingCart, contentDescription = null) },
                        text = { Text("Koszyk (${vm.itemCount}) · ${formatPrice(vm.summary.total)}") },
                        modifier = Modifier
                            .align(Alignment.BottomEnd)
                            .padding(24.dp),
                    )
                }
            }
            if (wide) {
                CartPanel(
                    vm = vm,
                    onCheckout = { vm.goTo(Screen.Checkout) },
                    modifier = Modifier
                        .width(400.dp)
                        .fillMaxHeight(),
                )
            }
        }
    }
}

@Composable
private fun CategoryRail(vm: OrderViewModel) {
    NavigationRail(containerColor = MaterialTheme.colorScheme.surface) {
        Column(
            Modifier.verticalScroll(rememberScrollState()),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            Spacer(Modifier.height(12.dp))
            NavigationRailItem(
                selected = vm.selectedCategoryId == null && vm.searchQuery.isBlank(),
                onClick = { vm.selectCategory(null) },
                icon = { Text("⭐", fontSize = 28.sp) },
                label = { Text("Polecane") },
            )
            vm.categories.forEach { category ->
                NavigationRailItem(
                    selected = vm.selectedCategoryId == category.id && vm.searchQuery.isBlank(),
                    onClick = { vm.selectCategory(category.id) },
                    icon = { Text(category.emoji, fontSize = 28.sp) },
                    label = { Text(category.name) },
                )
            }
            Spacer(Modifier.height(12.dp))
        }
    }
}

@Composable
private fun MenuHeader(vm: OrderViewModel) {
    Row(
        Modifier
            .fillMaxWidth()
            .padding(start = 24.dp, end = 24.dp, top = 20.dp, bottom = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(24.dp),
    ) {
        Column(Modifier.weight(1f)) {
            Text(MenuRepository.RESTAURANT_NAME, style = MaterialTheme.typography.headlineMedium)
            Text(
                vm.sectionTitle,
                style = MaterialTheme.typography.titleMedium,
                color = MaterialTheme.colorScheme.primary,
            )
        }
        OutlinedTextField(
            value = vm.searchQuery,
            onValueChange = vm::updateSearch,
            singleLine = true,
            placeholder = { Text("Szukaj dania…") },
            leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null) },
            trailingIcon = {
                if (vm.searchQuery.isNotEmpty()) {
                    IconButton(onClick = { vm.updateSearch("") }) {
                        Icon(Icons.Filled.Clear, contentDescription = "Wyczyść")
                    }
                }
            },
            shape = RoundedCornerShape(50),
            modifier = Modifier.width(320.dp),
        )
    }
}

@Composable
private fun DishGrid(vm: OrderViewModel, modifier: Modifier = Modifier) {
    val dishes = vm.visibleDishes
    if (dishes.isEmpty()) {
        Box(modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text("🔍", fontSize = 64.sp)
                Text("Nic nie znaleziono", style = MaterialTheme.typography.titleLarge)
            }
        }
        return
    }
    LazyVerticalGrid(
        columns = GridCells.Adaptive(minSize = 240.dp),
        contentPadding = PaddingValues(start = 24.dp, end = 24.dp, top = 12.dp, bottom = 100.dp),
        horizontalArrangement = Arrangement.spacedBy(20.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
        modifier = modifier.fillMaxSize(),
    ) {
        items(dishes, key = { it.id }) { dish ->
            DishCard(
                dish = dish,
                onOpen = { vm.openDish(dish) },
                onQuickAdd = {
                    if (dish.optionGroups.isEmpty()) vm.addToCart(dish, emptyList(), 1, "")
                    else vm.openDish(dish)
                },
            )
        }
    }
}

@Composable
private fun DishCard(dish: Dish, onOpen: () -> Unit, onQuickAdd: () -> Unit) {
    Card(
        shape = RoundedCornerShape(20.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        elevation = CardDefaults.cardElevation(defaultElevation = 2.dp),
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onOpen),
    ) {
        DishImage(
            dish,
            Modifier
                .fillMaxWidth()
                .height(140.dp),
        )
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(dish.name, style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(
                dish.description,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                minLines = 2,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.height(24.dp)) {
                if (dish.popular) TagChip("hit")
                dish.tags.forEach { TagChip(it) }
            }
            Row(
                Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    (if (dish.optionGroups.isNotEmpty()) "od " else "") + formatPrice(dish.price),
                    style = MaterialTheme.typography.titleMedium,
                    color = MaterialTheme.colorScheme.primary,
                )
                FilledIconButton(onClick = onQuickAdd, modifier = Modifier.size(44.dp)) {
                    Icon(Icons.Filled.Add, contentDescription = "Dodaj ${dish.name}")
                }
            }
        }
    }
}
