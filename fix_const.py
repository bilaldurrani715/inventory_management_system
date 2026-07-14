import subprocess
import re
import sys

def fix_const_errors(file_paths):
    for i in range(15): # max 15 iterations
        print(f"Iteration {i+1}...")
        
        try:
            result = subprocess.run(
                ["flutter", "analyze"] + file_paths,
                capture_output=True, text=True, shell=True
            )
            output = result.stdout + result.stderr
        except Exception as e:
            print("Failed to run flutter analyze:", e)
            return

        if "No issues found!" in output:
            print("All clear!")
            break

        fixes_made = 0
        lines = output.split('\n')
        
        for line in lines:
            match = re.search(r" (lib[\\/].*?\.dart):(\d+):(\d+)", line)
            if not match:
                continue
                
            filepath = match.group(1)
            line_num = int(match.group(2))
            
            try:
                with open(filepath, 'r', encoding='utf-8') as f:
                    file_lines = f.readlines()
                
                # Search backwards for 'const ' up to 10 lines
                found_const = False
                for j in range(line_num - 1, max(-1, line_num - 11), -1):
                    if j >= len(file_lines): continue
                    
                    if 'const ' in file_lines[j]:
                        file_lines[j] = file_lines[j].replace('const ', '')
                        fixes_made += 1
                        found_const = True
                        break
                        
                with open(filepath, 'w', encoding='utf-8') as f:
                    f.writelines(file_lines)
            except Exception as e:
                print(f"Error modifying {filepath}: {e}")

        if fixes_made == 0:
            print("No const fixes made, breaking.")
            break
        print(f"Made {fixes_made} fixes.")

if __name__ == "__main__":
    import glob
    files = glob.glob('lib/presentation/screens/reports/*.dart') + glob.glob('lib/presentation/screens/settings/*.dart')
    fix_const_errors(files)
