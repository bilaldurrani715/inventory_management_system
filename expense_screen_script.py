import sys

path = r'd:\RND projects\StudioProjects\inventory_management_system\lib\presentation\screens\Expense\expense_screen.dart'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

old_overview = '''                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Daily Overview',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.grey,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: vm.selectedDate,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime.now(),
                                );
                                if (picked != null) vm.changeDate(picked);
                              },
                              icon: const Icon(Icons.calendar_today, size: 16),
                              label: Text(_formatDate(vm.selectedDate)),
                            ),
                          ],
                        ),'''

new_overview = '''                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Overview',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.grey,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: vm.selectedFilter,
                                  icon: const Icon(Icons.calendar_today, size: 16),
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
                                  onChanged: (String? newValue) async {
                                    if (newValue != null) {
                                      if (newValue == 'Custom') {
                                        final picked = await showDateRangePicker(
                                          context: context,
                                          firstDate: DateTime(2020),
                                          lastDate: DateTime.now(),
                                        );
                                        if (picked != null) {
                                          vm.applyFilter('Custom', customStart: picked.start, customEnd: picked.end);
                                        }
                                      } else {
                                        vm.applyFilter(newValue);
                                      }
                                    }
                                  },
                                  items: <String>['All Time', 'Today', 'This Week', 'This Month', 'Custom']
                                      .map<DropdownMenuItem<String>>((String value) {
                                    return DropdownMenuItem<String>(
                                      value: value,
                                      child: Padding(
                                        padding: const EdgeInsets.only(right: 8.0),
                                        child: Text(value),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                          ],
                        ),'''

if old_overview in content:
    content = content.replace(old_overview, new_overview)
else:
    print('Error: Could not find old_overview')
    sys.exit(1)

old_header_overview = '''                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Daily Overview',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: vm.selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) vm.changeDate(picked);
                      },
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text(_formatDate(vm.selectedDate)),
                    ),
                  ],
                ),'''

new_header_overview = '''                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Overview',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: vm.selectedFilter,
                          icon: const Icon(Icons.calendar_today, size: 16),
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
                          onChanged: (String? newValue) async {
                            if (newValue != null) {
                              if (newValue == 'Custom') {
                                final picked = await showDateRangePicker(
                                  context: context,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime.now(),
                                );
                                if (picked != null) {
                                  vm.applyFilter('Custom', customStart: picked.start, customEnd: picked.end);
                                }
                              } else {
                                vm.applyFilter(newValue);
                              }
                            }
                          },
                          items: <String>['All Time', 'Today', 'This Week', 'This Month', 'Custom']
                              .map<DropdownMenuItem<String>>((String value) {
                            return DropdownMenuItem<String>(
                              value: value,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: Text(value),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                ),'''

if old_header_overview in content:
    content = content.replace(old_header_overview, new_header_overview)
else:
    print('Error: Could not find old_header_overview')
    sys.exit(1)

content = content.replace("'No expenses for this date',", "'No expenses for this period',")

with open(path, 'w', encoding='utf-8') as f:
    f.write(content)
print('Screen updated')
