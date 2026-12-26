function SimpleCard(props) {
  const [count, setCount] = FlexKit.useState(0);

  return (
    <View style={styles.card}>
      <Text style={styles.title}>{props.title}</Text>
      <Text style={styles.count}>{count}</Text>
      <Button title="Increment" onPress={() => setCount(count + 1)} />
    </View>
  );
}

const styles = FlexKit.StyleSheet.create({
  card: { padding: 16, backgroundColor: '#fff', borderRadius: 12 },
  title: { fontSize: 24, fontWeight: 'bold' },
  count: { fontSize: 18, color: '#333' },
});
