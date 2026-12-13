package pl.mostudio.jedzenie.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Button
import androidx.compose.material3.Checkbox
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import pl.mostudio.jedzenie.data.Dish
import pl.mostudio.jedzenie.data.DishOption
import pl.mostudio.jedzenie.data.formatPrice

@Composable
fun DishDialog(
    dish: Dish,
    onDismiss: () -> Unit,
    onAdd: (options: List<DishOption>, quantity: Int, note: String) -> Unit,
) {
    // Grupy jednokrotnego wyboru mają domyślnie zaznaczoną pierwszą opcję.
    var singleChoice by remember(dish) {
        mutableStateOf(
            dish.optionGroups.filter { !it.multiChoice }.associate { it.id to it.options.first().id }
        )
    }
    var multiChoice by remember(dish) { mutableStateOf(emptySet<String>()) }
    var quantity by remember(dish) { mutableStateOf(1) }
    var note by remember(dish) { mutableStateOf("") }

    val selectedOptions = dish.optionGroups.flatMap { group ->
        if (group.multiChoice) group.options.filter { it.id in multiChoice }
        else group.options.filter { it.id == singleChoice[group.id] }
    }
    val total = (dish.price + selectedOptions.sumOf { it.priceDelta }) * quantity

    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(
            shape = RoundedCornerShape(28.dp),
            color = MaterialTheme.colorScheme.surface,
            modifier = Modifier
                .padding(32.dp)
                .widthIn(max = 720.dp)
                .fillMaxWidth()
                .heightIn(max = 900.dp),
        ) {
            Column {
                Box {
                    DishImage(
                        dish,
                        Modifier
                            .fillMaxWidth()
                            .height(180.dp),
                        emojiSize = 88,
                    )
                    FilledTonalIconButton(
                        onClick = onDismiss,
                        modifier = Modifier
                            .align(Alignment.TopEnd)
                            .padding(12.dp),
                    ) {
                        Icon(Icons.Filled.Close, contentDescription = "Zamknij")
                    }
                }

                Column(
                    Modifier
                        .weight(1f, fill = false)
                        .verticalScroll(rememberScrollState())
                        .padding(horizontal = 28.dp, vertical = 20.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Text(dish.name, style = MaterialTheme.typography.headlineSmall)
                    Text(dish.description, style = MaterialTheme.typography.bodyLarge,
                        color = MaterialTheme.colorScheme.onSurfaceVariant)
                    if (dish.tags.isNotEmpty()) {
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) { dish.tags.forEach { TagChip(it) } }
                    }

                    dish.optionGroups.forEach { group ->
                        HorizontalDivider(Modifier.padding(vertical = 4.dp))
                        Text(
                            group.name + if (group.multiChoice) " (opcjonalnie)" else "",
                            style = MaterialTheme.typography.titleMedium,
                        )
                        group.options.forEach { option ->
                            if (group.multiChoice) {
                                val checked = option.id in multiChoice
                                OptionRow(
                                    option = option,
                                    modifier = Modifier.toggleable(
                                        value = checked,
                                        role = Role.Checkbox,
                                        onValueChange = {
                                            multiChoice = if (checked) multiChoice - option.id else multiChoice + option.id
                                        },
                                    ),
                                ) { Checkbox(checked = checked, onCheckedChange = null) }
                            } else {
                                val selected = singleChoice[group.id] == option.id
                                OptionRow(
                                    option = option,
                                    modifier = Modifier.selectable(
                                        selected = selected,
                                        role = Role.RadioButton,
                                        onClick = { singleChoice = singleChoice + (group.id to option.id) },
                                    ),
                                ) { RadioButton(selected = selected, onClick = null) }
                            }
                        }
                    }

                    HorizontalDivider(Modifier.padding(vertical = 4.dp))
                    OutlinedTextField(
                        value = note,
                        onValueChange = { if (it.length <= 120) note = it },
                        label = { Text("Uwagi do dania (np. bez cebuli)") },
                        modifier = Modifier.fillMaxWidth(),
                    )
                }

                HorizontalDivider()
                Row(
                    Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 28.dp, vertical = 16.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    QuantityStepper(
                        quantity = quantity,
                        onMinus = { quantity-- },
                        onPlus = { quantity++ },
                        minusEnabled = quantity > 1,
                        buttonSize = 48.dp,
                    )
                    Spacer(Modifier.weight(1f))
                    Button(
                        onClick = { onAdd(selectedOptions, quantity, note) },
                        modifier = Modifier.height(56.dp),
                    ) {
                        Text("Dodaj do koszyka · ${formatPrice(total)}")
                    }
                }
            }
        }
    }
}

@Composable
private fun OptionRow(
    option: DishOption,
    modifier: Modifier,
    control: @Composable () -> Unit,
) {
    Row(
        modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        control()
        Text(option.name, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.weight(1f))
        if (option.priceDelta > 0) {
            Text("+ ${formatPrice(option.priceDelta)}", color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}
