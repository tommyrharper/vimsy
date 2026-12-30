package app.pocket;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.os.Bundle;
import android.view.Gravity;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.io.IOException;
import java.io.InputStream;
import java.io.PrintWriter;
import java.util.Scanner;

public class MainActivity extends Activity {
    static final String GREETING = "Hello from your pocket";

    // Android calls this when the app opens. It fills the screen, top to bottom.
    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        catchCrashes();
        String crash = lastCrash();
        if (!crash.isEmpty()) {
            showCrash(crash);
            return;
        }

        LinearLayout middle = column();
        middle.addView(text(GREETING, 32));

        LinearLayout page = column();
        page.addView(middle, new LinearLayout.LayoutParams(-1, 0, 1)); // full width, all the height left over
        page.addView(text(buildWord(), 14));
        show(page);
    }

    // From here down is plumbing. You can leave it alone.

    private TextView text(String words, int size) {
        TextView view = new TextView(this);
        view.setText(words);
        view.setTextSize(size);
        view.setGravity(Gravity.CENTER);
        view.setPadding(48, 24, 48, 24);
        return view;
    }

    private LinearLayout column() {
        LinearLayout column = new LinearLayout(this);
        column.setOrientation(LinearLayout.VERTICAL);
        column.setGravity(Gravity.CENTER);
        return column;
    }

    private void show(LinearLayout page) {
        page.setFitsSystemWindows(true); // keeps clear of the clock and the navigation bar
        setContentView(page);
    }

    // The Lighthouse packs a new word into every build.
    private String buildWord() {
        try {
            return read(getAssets().open("lighthouse.txt"));
        } catch (IOException missing) {
            return "";
        }
    }

    private static String read(InputStream file) {
        try (Scanner scanner = new Scanner(file, "UTF-8").useDelimiter("\\A")) {
            return scanner.hasNext() ? scanner.next().trim() : "";
        }
    }

    // If the app crashes, what Java said is kept, and shown the next time it opens.

    private static final String CRASH = "crash.txt";
    private static final Thread.UncaughtExceptionHandler ANDROID = Thread.getDefaultUncaughtExceptionHandler();

    private void catchCrashes() {
        Thread.setDefaultUncaughtExceptionHandler((thread, crash) -> {
            try (PrintWriter out = new PrintWriter(openFileOutput(CRASH, MODE_PRIVATE))) {
                crash.printStackTrace(out);
            } catch (IOException full) {
                // Nowhere to write it: Android still reports the crash.
            }
            ANDROID.uncaughtException(thread, crash);
        });
    }

    private String lastCrash() {
        try {
            return read(openFileInput(CRASH));
        } catch (IOException none) {
            return "";
        }
    }

    private void showCrash(String crash) {
        TextView trace = text(crash, 12);
        trace.setGravity(Gravity.START);
        ScrollView scroll = new ScrollView(this);
        scroll.addView(trace);

        Button copy = new Button(this);
        copy.setText("Copy");
        copy.setOnClickListener(tap -> {
            getSystemService(ClipboardManager.class).setPrimaryClip(ClipData.newPlainText("crash", crash));
            copy.setText("Copied");
        });

        Button close = new Button(this);
        close.setText("Try again");
        close.setOnClickListener(tap -> {
            deleteFile(CRASH);
            recreate();
        });

        LinearLayout page = column();
        page.addView(text("Last time, the app crashed. Java said:", 18));
        page.addView(scroll, new LinearLayout.LayoutParams(-1, 0, 1));
        page.addView(copy);
        page.addView(close);
        show(page);
    }
}
